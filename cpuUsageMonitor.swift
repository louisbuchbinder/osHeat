import SwiftUI
import Darwin

// Posted by the AppDelegate when the main window is shown (true) or hidden (false),
// so SwiftUI subviews can pause work even if AppKit window ordering doesn't fire onDisappear.
extension Notification.Name {
    static let osHeatMainWindowVisibility = Notification.Name("osHeatMainWindowVisibility")
}

// MARK: - Standalone Transparent View Component
struct CPUUsageMonitorView: View {
    @State private var cpuMonitor = SystemCPUMonitor()

    var body: some View {
        HStack(spacing: 6) {
            if cpuMonitor.coreUsages.isEmpty {
                VStack(spacing: 6) {
                    ProgressView()
                    Text("Fetching CPU statistics...")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ForEach(0..<cpuMonitor.coreUsages.count, id: \.self) { index in
                    CPUCoreGauge(usage: cpuMonitor.coreUsages[index])
                }
            }
        }
        // Background removed here
        .frame(height: 110)
        .onAppear {
            cpuMonitor.start()
        }
        .onDisappear {
            cpuMonitor.stop()
        }
        .onReceive(NotificationCenter.default.publisher(for: .osHeatMainWindowVisibility)) { note in
            if note.object as? Bool == true {
                cpuMonitor.start()
            } else {
                cpuMonitor.stop()
            }
        }
    }
}

// MARK: - Transparent CPU Gauge Column
private struct CPUCoreGauge: View {
    var usage: Double
    var totalSegments: Int = 16

    private let activeColor = Color(red: 0.40, green: 0.78, blue: 1.00)
    // Dim gray for inactive segments so they remain visible on transparent backgrounds
    private let inactiveColor = Color.primary.opacity(0.12)

    var body: some View {
        VStack(spacing: 2) {
            ForEach((0..<totalSegments).reversed(), id: \.self) { index in
                let segmentValue = Double(index + 1) / Double(totalSegments)
                let isActive = usage >= (segmentValue - (1.0 / Double(totalSegments))) && usage > 0.001
                
                Capsule()
                    .fill(isActive ? activeColor : inactiveColor)
                    .frame(height: 3)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Core Monitoring Engine
@Observable
private final class SystemCPUMonitor {
    var coreUsages: [Double] = []

    private var previousInfo: processor_info_array_t?
    private var previousInfoCount: mach_msg_type_number_t = 0
    @ObservationIgnored private var monitoringTask: Task<Void, Never>?

    deinit {
        monitoringTask?.cancel()
        deallocatePreviousInfo()
    }

    /// Starts the 1 Hz sampling loop. No-op if already running.
    @MainActor
    func start() {
        if let task = monitoringTask, !task.isCancelled {
            return
        }

        let task = Task { [weak self] in
            guard let self else { return }
            self.updateCPUUsage()

            while !Task.isCancelled {
                // Properly honor cancellation: if the task is cancelled,
                // sleep throws and we exit the loop instead of busy-spinning.
                do {
                    try await Task.sleep(nanoseconds: 1_000_000_000) // 1 second
                } catch {
                    break
                }
                self.updateCPUUsage()
            }
        }
        monitoringTask = task
    }

    /// Stops the sampling loop. Safe to call when not running.
    @MainActor
    func stop() {
        monitoringTask?.cancel()
        monitoringTask = nil
    }

    private func updateCPUUsage() {
        var numCPUs: natural_t = 0
        var cpuInfo: processor_info_array_t?
        var numCPUInfo: mach_msg_type_number_t = 0

        let result = host_processor_info(
            mach_host_self(),
            PROCESSOR_CPU_LOAD_INFO,
            &numCPUs,
            &cpuInfo,
            &numCPUInfo
        )

        guard result == KERN_SUCCESS, let currentInfo = cpuInfo else { return }

        if let prevInfo = previousInfo {
            var newUsages: [Double] = []

            for i in 0..<Int(numCPUs) {
                let baseIndex = Int(CPU_STATE_MAX) * i
                
                let user    = UInt32(bitPattern: currentInfo[baseIndex + Int(CPU_STATE_USER)])
                let prevUser = UInt32(bitPattern: prevInfo[baseIndex + Int(CPU_STATE_USER)])
                
                let system    = UInt32(bitPattern: currentInfo[baseIndex + Int(CPU_STATE_SYSTEM)])
                let prevSystem = UInt32(bitPattern: prevInfo[baseIndex + Int(CPU_STATE_SYSTEM)])
                
                let idle    = UInt32(bitPattern: currentInfo[baseIndex + Int(CPU_STATE_IDLE)])
                let prevIdle = UInt32(bitPattern: prevInfo[baseIndex + Int(CPU_STATE_IDLE)])
                
                let nice    = UInt32(bitPattern: currentInfo[baseIndex + Int(CPU_STATE_NICE)])
                let prevNice = UInt32(bitPattern: prevInfo[baseIndex + Int(CPU_STATE_NICE)])

                let userDelta   = Double(user >= prevUser ? user - prevUser : 0)
                let systemDelta = Double(system >= prevSystem ? system - prevSystem : 0)
                let idleDelta   = Double(idle >= prevIdle ? idle - prevIdle : 0)
                let niceDelta   = Double(nice >= prevNice ? nice - prevNice : 0)

                let busyTicks = userDelta + systemDelta + niceDelta
                let totalTicks = busyTicks + idleDelta

                let usage = totalTicks > 0 ? (busyTicks / totalTicks) : 0.0
                newUsages.append(max(0.0, min(1.0, usage)))
            }

            DispatchQueue.main.async {
                self.coreUsages = newUsages
            }
        }

        deallocatePreviousInfo()
        previousInfo = currentInfo
        previousInfoCount = numCPUInfo
    }

    private func deallocatePreviousInfo() {
        if let prev = previousInfo {
            let size = MemoryLayout<integer_t>.stride * Int(previousInfoCount)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: prev), vm_size_t(size))
            previousInfo = nil
        }
    }
}
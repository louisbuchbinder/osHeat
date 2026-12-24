import Foundation

/// Keeps a chosen number of CPU cores busy for a fixed duration — the app's
/// whole reason to exist, now in plain Swift.
///
/// This is the native replacement for the Go `libext` c-archive
/// (`StartGoHeating` / `StopGoHeating` / `IsGoHeatingActive`). The Go
/// version of the same logic lives on as the c-archive example in
/// `//examples/go-c-archive`.
///
/// Design: one thread per virtual core spins on a semaphore poll (a past
/// deadline returns `.timedOut` immediately, entirely in user space), and
/// a generation counter invalidates stale expiry callbacks. All state is
/// main-thread only; each worker touches nothing but its own semaphore.
final class Heater {
    static let shared = Heater()

    /// Bumped on every start and stop so a pending expiry callback from a
    /// previous run does nothing.
    private var generation = 0

    /// One semaphore per live worker; stop() signals all of them.
    private var stops: [DispatchSemaphore] = []

    private var threads: [Thread] = []

    private(set) var isActive = false

    /// Heat `numCPU` cores for `durationSeconds`. A no-op when already
    /// heating, matching the old Go core.
    func start(numCPU: Int, durationSeconds: Int) {
        guard !isActive else { return }
        isActive = true
        generation += 1

        let cores = max(1, min(numCPU, ProcessInfo.processInfo.activeProcessorCount))
        for index in 0..<cores {
            let stop = DispatchSemaphore(value: 0)
            stops.append(stop)
            let thread = Thread {
                // Tight spin; the semaphore poll is what hogs the core. The
                // accumulator keeps the loop body from folding away.
                var burn: UInt64 = 0
                while stop.wait(timeout: .now()) == .timedOut {
                    burn = burn &+ 0x9E37_79B9_7F4A_7C15
                }
                _ = burn
            }
            thread.qualityOfService = .userInitiated
            thread.name = "osHeat.heater.\(index)"
            threads.append(thread)
            thread.start()
        }

        if durationSeconds > 0 {
            let run = generation
            DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(durationSeconds)) { [weak self] in
                guard let self, self.generation == run else { return }
                self.stop()
            }
        }
    }

    /// End the current run early. Safe when idle.
    func stop() {
        generation += 1
        stops.forEach { $0.signal() }
        stops.removeAll()
        threads.removeAll()
        isActive = false
    }
}

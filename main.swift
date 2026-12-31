import Cocoa
import Foundation
import SwiftUI

// MARK: - State Management Object
class AppStateManager: ObservableObject {
    @Published var chosenDuration: Int = 60
    @Published var targetCPUPercentage: Double = 0.50 // Default to 50% (Medium)
    @Published var statusText: String = "Status: Idle"
    @Published var heatingActive: Bool = false
    @Published var remainingSeconds: Int = 0
    @Published var isNominal: Bool = true
    @Published var thermalState: ProcessInfo.ThermalState = .nominal
    
    let maxCPUCount: Int = ProcessInfo.processInfo.processorCount
    
    // Preset percentage options: (Label, Percentage)
    let cpuPresetOptions: [(title: String, percentage: Double)] = [
        ("25% (S)", 0.25),
        ("50% (M)", 0.50),
        ("75% (L)", 0.75),
        ("100% (XL)", 1.00)
    ]
    
    /// Dynamically calculates exact core count based on selected percentage
    var calculatedCPUCount: Int {
        let cores = Int(round(Double(maxCPUCount) * targetCPUPercentage))
        return max(1, min(maxCPUCount, cores))
    }
    
    @Published var isMenuBarEnabled: Bool {
        didSet {
            UserDefaults.standard.set(isMenuBarEnabled, forKey: "isMenuBarEnabled")
            NotificationCenter.default.post(name: Notification.Name("ToggleMenuBarVisibility"), object: isMenuBarEnabled)
        }
    }
    
    init() {
        if UserDefaults.standard.object(forKey: "isMenuBarEnabled") == nil {
            UserDefaults.standard.set(false, forKey: "isMenuBarEnabled")
        }
        self.isMenuBarEnabled = UserDefaults.standard.bool(forKey: "isMenuBarEnabled")
    }
}

// MARK: - Canonical macOS SwiftUI View
struct MainWindowView: View {
    @ObservedObject var stateManager: AppStateManager
    var onToggleHeating: () -> Void
    
    let durationOptions = [
        ("30 Seconds", 30),
        ("1 Minute", 60),
        ("2 Minutes", 120),
        ("5 Minutes", 300)
    ]
    
    var body: some View {
            VStack(alignment: .leading, spacing: 16) {
                // Header
                HStack(alignment: .center, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(nsImage: NSApplication.shared.applicationIconImage)
                            .resizable()
                            .aspectRatio(contentMode: .fit)
                            .frame(width: 32, height: 32)
                        Text("osHeat")
                            .font(.title)
                            .fontWeight(.bold)
                    }
                    Spacer()
                    
                    // Thermal Status Indicator
                    HStack(spacing: 6) {
                        Image(systemName: statusIconName)
                            .foregroundColor(statusColor)
                        Text(stateManager.statusText)
                            .font(.body)
                            .foregroundColor(statusColor)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(statusColor.opacity(0.1))
                    .cornerRadius(6)
                }

                // Divider
                Text("").frame(height: 1).background(Color(NSColor.separatorColor))

                // Control Button & Progress indicator
                HStack {
                    if stateManager.heatingActive {
                        HStack(spacing: 8) {
                            ProgressView()
                                .scaleEffect(0.7)
                                .frame(width: 16, height: 16)
                            Text("Active: \(stateManager.remainingSeconds)s remaining")
                                .foregroundColor(.secondary)
                        }
                    } else if heatingBlocked {
                        Text("Heating disabled due to elevated thermal state.")
                            .foregroundColor(statusColor)
                    } else {
                        Text("Ready to start heating.")
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer()
                    
                    Button(action: onToggleHeating) {
                        Text(stateManager.heatingActive ? "Stop Heating" : "Start Heating")
                            .frame(minWidth: 100)
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(heatingBlocked)
                    // .disabled already dims the label; the extra opacity makes
                    // the blocked state obvious on light and dark appearances.
                    .opacity(heatingBlocked ? 0.4 : 1)
                }
                
                Divider()

                // Duration Selection Picker
                HStack {
                    Text("Heating Duration:")
                        .fontWeight(.medium)
                    
                    Spacer(minLength: 12)
                        .frame(maxWidth: 40)

                    Picker("", selection: $stateManager.chosenDuration) {
                        ForEach(durationOptions, id: \.1) { option in
                            Text(option.0).tag(option.1)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 300)
                    .disabled(stateManager.heatingActive || !stateManager.isNominal)
                }
                
                // Duration Selection Picker
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Target CPU Load:")
                            .fontWeight(.medium)
                        Text("\(stateManager.calculatedCPUCount) of \(stateManager.maxCPUCount) Cores")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    
                    Spacer(minLength: 12)
                        .frame(maxWidth: 40)
                    
                    Picker("", selection: $stateManager.targetCPUPercentage) {
                        ForEach(stateManager.cpuPresetOptions, id: \.percentage) { option in
                            Text(option.title).tag(option.percentage)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 280)
                    .disabled(stateManager.heatingActive || !stateManager.isNominal)
                }

                Divider()
                Text("System CPU Monitor:")
                        .fontWeight(.medium)
                // Compact CPU Gauge
                CPUUsageMonitorView()
                
                Divider()
                
                // App Preferences
                Toggle("Enable Menu Bar Control Panel", isOn: $stateManager.isMenuBarEnabled)
                    .toggleStyle(.checkbox)
                    .font(.callout)
            }
            .padding(20)
            .frame(width: 500)
    }
    
    /// True when heating cannot start because macOS reports a thermal state
    /// above nominal. Heating already stops itself when the state rises, so
    /// the active case never counts as blocked.
    private var heatingBlocked: Bool {
        !stateManager.isNominal && !stateManager.heatingActive
    }

    private var statusColor: Color {
        if !stateManager.isNominal {
            return stateManager.thermalState == .fair ? .orange : .red
        }
        return stateManager.heatingActive ? .orange : .green
    }
    
    private var statusIconName: String {
        if !stateManager.isNominal {
            return stateManager.thermalState == .fair ? "exclamationmark.circle.fill" : "exclamationmark.triangle.fill"
        }
        return stateManager.heatingActive ? "flame.fill" : "thermometer.medium"
    }
}

// MARK: - App Delegate
class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    var statusItem: NSStatusItem?
    var mainWindow: NSWindow?
    
    private var UIUpdateTimer: Timer?
    private var heatingEndTime: Date?
    
    // Change-detection caches so idle ticks don't trigger SwiftUI re-renders
    // or needless AppKit object churn.
    private var lastStatusImageName: String?
    private var lastCloseButtonEnabled: Bool?
    private var lastMenuState: (heating: Bool, nominal: Bool, duration: Int, percentage: Double)?
    
    private let stateManager = AppStateManager()
    
    /// Assigns to a @Published property only when the value actually changes,
    /// avoiding spurious SwiftUI invalidation on every timer tick.
    private func publish<T: Equatable>(_ keyPath: ReferenceWritableKeyPath<AppStateManager, T>, _ value: T) {
        if stateManager[keyPath: keyPath] != value {
            stateManager[keyPath: keyPath] = value
        }
    }
    
    /// Updates the status bar button image only when the symbol actually changes.
    private func setStatusItemImage(_ name: String, description: String) {
        guard name != lastStatusImageName else { return }
        lastStatusImageName = name
        statusItem?.button?.image = NSImage(systemSymbolName: name, accessibilityDescription: description)
    }
    
    /// Sets a menu item title only when it differs, avoiding needless menu invalidation.
    private func setMenuTitle(_ item: NSMenuItem, _ title: String) {
        if item.title != title {
            item.title = title
        }
    }
    
    private let statusLabelItem = NSMenuItem(title: "Status: Idle", action: nil, keyEquivalent: "")
    private let toggleHeatingItem = NSMenuItem(title: "Start Heating", action: #selector(toggleHeating), keyEquivalent: "")
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        
        buildMainMenu()
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleMenuBarToggle(_:)),
            name: Notification.Name("ToggleMenuBarVisibility"),
            object: nil
        )
        
        setupStatusItem()
        buildMenu()
        setupMainWindow()
        
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.refreshApplicationState()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.UIUpdateTimer = timer
        
        refreshApplicationState()
    }
    
    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "thermometer.snowflake", accessibilityDescription: "osHeat")
        }
        statusItem?.isVisible = stateManager.isMenuBarEnabled
    }
    
    private func setupMainWindow() {
        let contentView = MainWindowView(stateManager: stateManager) { [weak self] in
            self?.toggleHeating()
        }
        
        let window = NSWindow(
            contentRect: .zero,
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered, 
            defer: false
        )
        
        window.title = "osHeat"
        window.contentViewController = NSHostingController(rootView: contentView)
        window.center()
        window.delegate = self
        window.makeKeyAndOrderFront(nil)
        
        self.mainWindow = window
    }
    
    private func buildMainMenu() {
        let mainMenu = NSMenu()
        
        // App Main Menu Dropdown
        let appMenuItem = NSMenuItem()
        mainMenu.addItem(appMenuItem)
        
        let appMenu = NSMenu()
        appMenuItem.submenu = appMenu
        
        appMenu.addItem(NSMenuItem(title: "About osHeat", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: ""))
        appMenu.addItem(NSMenuItem.separator())
        
        // Window-only close option (Cmd + W)
        let closeWindowItem = NSMenuItem(title: "Close Window", action: #selector(hideMainWindow), keyEquivalent: "w")
        appMenu.addItem(closeWindowItem)
        appMenu.addItem(NSMenuItem.separator())
        
        // System wide full exit (Cmd + Q)
        let quitItem = NSMenuItem(title: "Quit osHeat", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenu.addItem(quitItem)
        
        NSApp.mainMenu = mainMenu
    }
    
    @objc func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        if menuItem.action == #selector(hideMainWindow) {
            return stateManager.isMenuBarEnabled
        }
        return true
    }
    
    @objc private func hideMainWindow() {
        guard stateManager.isMenuBarEnabled else { return }
        mainWindow?.orderOut(nil)
        NSApp.setActivationPolicy(.accessory)
        NotificationCenter.default.post(name: .osHeatMainWindowVisibility, object: false)
    }
    
    @objc private func handleMenuBarToggle(_ notification: Notification) {
        if let isVisible = notification.object as? Bool {
            statusItem?.isVisible = isVisible
            refreshApplicationState()
        }
    }
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            mainWindow?.makeKeyAndOrderFront(nil)
            NotificationCenter.default.post(name: .osHeatMainWindowVisibility, object: true)
        }
        return true
    }
    
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if stateManager.isMenuBarEnabled {
            hideMainWindow()
        }
        return false
    }
    
    private func buildMenu() {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Show Main Control Panel", action: #selector(showMainWindow), keyEquivalent: "o"))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(statusLabelItem)
        menu.addItem(NSMenuItem.separator())
        
        // Duration Submenu
        let durationMenu = NSMenu()
        let durationWrapperItem = NSMenuItem(title: "Heating Duration", action: nil, keyEquivalent: "")
        durationWrapperItem.submenu = durationMenu
        
        let durations = [("30 Seconds", 30), ("1 Minute", 60), ("2 Minutes", 120), ("5 Minutes", 300)]
        for (title, secs) in durations {
            let item = NSMenuItem(title: title, action: #selector(setDuration(_:)), keyEquivalent: "")
            item.representedObject = secs
            if secs == stateManager.chosenDuration { item.state = .on }
            durationMenu.addItem(item)
        }
        menu.addItem(durationWrapperItem)

        // CPU Target Submenu (Percentage Tiers)
        let cpuMenu = NSMenu()
        let cpuWrapperItem = NSMenuItem(title: "Target CPU Load", action: nil, keyEquivalent: "")
        cpuWrapperItem.submenu = cpuMenu

        for option in stateManager.cpuPresetOptions {
            let cores = max(1, Int(round(Double(stateManager.maxCPUCount) * option.percentage)))
            let title = "\(option.title) — \(cores) Cores"
            let item = NSMenuItem(title: title, action: #selector(setCPUPercentage(_:)), keyEquivalent: "")
            item.representedObject = option.percentage
            if option.percentage == stateManager.targetCPUPercentage { item.state = .on }
            cpuMenu.addItem(item)
        }
        menu.addItem(cpuWrapperItem)

        menu.addItem(NSMenuItem.separator())
        
        toggleHeatingItem.target = self
        menu.addItem(toggleHeatingItem)
        
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem?.menu = menu
    }
    
    @objc private func showMainWindow() {
        mainWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        NSApp.setActivationPolicy(.regular)
        NotificationCenter.default.post(name: .osHeatMainWindowVisibility, object: true)
    }

    @objc private func setCPUPercentage(_ sender: NSMenuItem) {
        guard !stateManager.heatingActive && stateManager.isNominal else { return }
        if let percentage = sender.representedObject as? Double {
            stateManager.targetCPUPercentage = percentage
            syncMenuChecks()
        }
    }

    @objc private func setDuration(_ sender: NSMenuItem) {
        guard !stateManager.heatingActive && stateManager.isNominal else { return }
        let secs = sender.representedObject as! Int
        stateManager.chosenDuration = secs
        syncMenuChecks()
    }
    
    private func syncMenuChecks(force: Bool = false) {
        // Skip the whole walk when nothing relevant changed since the last sync.
        let current = (heating: stateManager.heatingActive,
                       nominal: stateManager.isNominal,
                       duration: stateManager.chosenDuration,
                       percentage: stateManager.targetCPUPercentage)
        if !force, let last = lastMenuState, current == last {
            return
        }
        lastMenuState = current
        
        let isDisabled = stateManager.heatingActive || !stateManager.isNominal
        
        // Disable/enable top-level submenu items in the menu bar dropdown
        statusItem?.menu?.item(withTitle: "Heating Duration")?.isEnabled = !isDisabled
        statusItem?.menu?.item(withTitle: "Target CPU Load")?.isEnabled = !isDisabled
        
        // Keep checkmarks updated
        if let durationSubmenu = statusItem?.menu?.item(withTitle: "Heating Duration")?.submenu {
            for item in durationSubmenu.items {
                if let secs = item.representedObject as? Int {
                    item.state = (secs == stateManager.chosenDuration) ? .on : .off
                }
            }
        }
        
        if let cpuSubmenu = statusItem?.menu?.item(withTitle: "Target CPU Load")?.submenu {
            for item in cpuSubmenu.items {
                if let percentage = item.representedObject as? Double {
                    item.state = (percentage == stateManager.targetCPUPercentage) ? .on : .off
                }
            }
        }
    }
    
    private func refreshApplicationState() {
        let currentThermalState = ProcessInfo.processInfo.thermalState
        let isNominal = (currentThermalState == .nominal)
        let heatingIsActive = Heater.shared.isActive
        
        // Only publish on actual change so idle ticks don't invalidate the SwiftUI tree.
        publish(\AppStateManager.thermalState, currentThermalState)
        publish(\AppStateManager.isNominal, isNominal)
        publish(\AppStateManager.heatingActive, heatingIsActive)
        
        // Skip all AppKit menu-bar/status-item updates when that UI is hidden.
        // Change-detection caches only record applied values, so everything
        // refreshes correctly the moment the menu bar becomes visible again.
        let menuBarVisible = stateManager.isMenuBarEnabled
        if menuBarVisible {
            syncMenuChecks()
        }
        
        if let closeButton = mainWindow?.standardWindowButton(.closeButton) {
            let enabled = stateManager.isMenuBarEnabled
            if enabled != lastCloseButtonEnabled {
                lastCloseButtonEnabled = enabled
                closeButton.isEnabled = enabled
            }
        }
        
        if !isNominal {
            if heatingIsActive {
                Heater.shared.stop()
                heatingEndTime = nil
            }
            
            if currentThermalState == .fair {
                let text = "Warning: Elevated Thermal State (Fair)"
                publish(\AppStateManager.statusText, text)
                if menuBarVisible {
                    setMenuTitle(statusLabelItem, text)
                    setStatusItemImage("exclamationmark.circle.fill", description: "Thermal Fair Warning")
                }
            } else {
                let text = "Warning: System Too Hot!"
                publish(\AppStateManager.statusText, text)
                if menuBarVisible {
                    setMenuTitle(statusLabelItem, text)
                    setStatusItemImage("exclamationmark.triangle.fill", description: "Overheating")
                }
            }
            
            if menuBarVisible {
                setMenuTitle(toggleHeatingItem, "Start Heating")
                toggleHeatingItem.isEnabled = false
            }
            
        } else {
            if menuBarVisible {
                toggleHeatingItem.isEnabled = true
            }
            if heatingIsActive {
                publish(\AppStateManager.statusText, "Status: Nominal (Heating)")
                if let end = heatingEndTime {
                    let remaining = max(0, Int(ceil(end.timeIntervalSinceNow)))
                    publish(\AppStateManager.remainingSeconds, remaining)
                    if menuBarVisible {
                        setMenuTitle(statusLabelItem, "Heating Active: \(remaining)s left")
                    }
                } else if menuBarVisible {
                    setMenuTitle(statusLabelItem, "Heating Active")
                }
                if menuBarVisible {
                    setMenuTitle(toggleHeatingItem, "Stop Heating")
                    setStatusItemImage("flame.fill", description: "Active")
                }
            } else {
                let text = "Status: Nominal (Ready)"
                publish(\AppStateManager.statusText, text)
                heatingEndTime = nil
                if menuBarVisible {
                    setMenuTitle(toggleHeatingItem, "Start Heating")
                    setMenuTitle(statusLabelItem, text)
                    setStatusItemImage("thermometer.medium", description: "Nominal")
                }
            }
        }
    }
    
    @objc private func toggleHeating() {
        if Heater.shared.isActive {
            Heater.shared.stop()
            heatingEndTime = nil
        } else {
            let currentThermalState = ProcessInfo.processInfo.thermalState
            guard currentThermalState == .nominal else { return }
            
            heatingEndTime = Date().addingTimeInterval(TimeInterval(stateManager.chosenDuration))
            Heater.shared.start(
                numCPU: stateManager.calculatedCPUCount,
                durationSeconds: stateManager.chosenDuration
            )
        }
        refreshApplicationState()
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        Heater.shared.stop()
        UIUpdateTimer?.invalidate()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
import AeroMouseCore
import AppKit
import os
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private enum Status: String {
        case ready = "Ready to switch workspaces"
        case off = "Turned off"
        case needsPermission = "Accessibility permission is missing"
        case tapFailed = "macOS refused the mouse listener. Quit and reopen AeroMouse"
        case noCLI = "The aerospace command was not found"
        case notRunning = "AeroSpace isn’t running"

        /// A template image from Resources. scripts/make-icons.swift makes them.
        var icon: NSImage? {
            let name = switch self {
            case .ready: "MenuReady"
            case .off: "MenuOff"
            default: "MenuAttention"
            }
            let image = NSImage(named: name)
            image?.isTemplate = true
            image?.accessibilityDescription = "AeroMouse: \(rawValue)"
            return image
        }
    }

    private let log = Logger(subsystem: "com.chaitanya.aeromouse", category: "app")
    private let defaults = UserDefaults.standard
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let client = AeroSpaceClient()
    private var timer: Timer?
    private var lastError: String?
    private var cliPath: String?
    private var status: Status?

    /// Read from the gesture tap's thread.
    private let isReady = OSAllocatedUnfairLock(initialState: false)

    private var sideButtons = ButtonTracker()
    private lazy var sideButtonTap = EventTap(
        [.otherMouseDown, .otherMouseUp], runLoop: CFRunLoopGetMain(),
        handler: { [unowned self] _, type, event in handleSideButton(type, event) ? event : nil }
    )
    private lazy var gestureTap = GestureTap(
        canStart: { [isReady] in isReady.withLock { $0 } },
        onSwitch: { [weak self] change in
            DispatchQueue.main.async { self?.switchWorkspace(change.direction, at: change.origin) }
        }
    )

    private lazy var swipeTap = SwipeTap(
        onSwipe: { [weak self] direction, point in
            guard let self, status == .ready else { return }
            switchWorkspace(direction, at: point)
        },
        onTouchesLost: { [weak self] in self?.relaunch() }
    )

    // MARK: Settings

    private var enabled: Bool {
        get { defaults.object(forKey: "enabled") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "enabled") }
    }

    private lazy var sensitivity = SensitivitySettings(defaults: defaults)

    private func applySensitivity() {
        gestureTap.setThreshold(sensitivity.drag.dragDistance)
        swipeTap.setThreshold(sensitivity.swipe.swipeDistance)
    }

    // MARK: Status

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu

        // Shows the system prompt and adds AeroMouse to the Accessibility list.
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)

        applySensitivity()
        refresh()
        // macOS sends no notification when the permission changes.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
        timer.tolerance = 0.5
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func refresh() {
        let new = currentStatus()
        guard new != status else { return }
        status = new
        isReady.withLock { $0 = new == .ready }
        log.notice("Status: \(new.rawValue, privacy: .public)")

        statusItem.button?.image = new.icon
        statusItem.button?.toolTip = "AeroMouse: \(new.rawValue)"
    }

    private func currentStatus() -> Status {
        guard AXIsProcessTrusted() else {
            sideButtonTap.stop()
            gestureTap.stop()
            swipeTap.stop()
            return .needsPermission
        }
        guard sideButtonTap.start(), gestureTap.start(), swipeTap.start() else { return .tapFailed }
        cliPath = AeroSpaceClient.cliPath
        if !enabled { return .off }
        if cliPath == nil { return .noCLI }
        return AeroSpaceClient.isRunning ? .ready : .notRunning
    }

    /// After some wakes, AppKit loses the trackpad and reports no touches until the
    /// process restarts, so restart.
    private func relaunch() {
        log.notice("No trackpad touches; relaunching")
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.activates = false
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: configuration) { app, _ in
            if app != nil { DispatchQueue.main.async { NSApp.terminate(nil) } }
        }
    }

    // MARK: Switching

    /// Returns whether the event should reach the app.
    private func handleSideButton(_ type: CGEventType, _ event: CGEvent) -> Bool {
        let button = Int(event.getIntegerValueField(.mouseEventButtonNumber))
        let decision = sideButtons.handle(type == .otherMouseDown ? .down : .up, button: button) {
            status == .ready && PointerPlace.at(event.location, appKitPoint: event.unflippedLocation) != .app
        }
        switch decision {
        case .passThrough: return true
        case .swallow: return false
        case .swallowAndSwitch(let direction):
            switchWorkspace(direction, at: event.location)
            return false
        }
    }

    /// Switches the monitor that contains `point`, in Core Graphics coordinates.
    private func switchWorkspace(_ direction: Direction, at point: CGPoint) {
        let screens = NSScreen.screens
        guard let cliPath, let primary = screens.first else { return }
        let appKitPoint = NSPoint(x: point.x, y: primary.frame.maxY - point.y)
        guard let index = screens.firstIndex(where: { NSMouseInRect(appKitPoint, $0.frame, false) }) else { return }
        client.switchWorkspace(direction, onScreen: index + 1, cli: cliPath) { [weak self] error in
            self?.lastError = error
            if let error { self?.log.error("Switch failed: \(error, privacy: .public)") }
        }
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        refresh()
        menu.removeAllItems()

        let status = status ?? .needsPermission
        add(status.rawValue, to: menu).isEnabled = false
        if status == .needsPermission {
            add("Open Accessibility Settings…", #selector(openAccessibilitySettings), to: menu)
        } else if status == .notRunning {
            add("Open AeroSpace", #selector(openAeroSpace), to: menu)
        } else if let lastError {
            add("Last switch failed: \(lastError)", to: menu).isEnabled = false
        }
        menu.addItem(.separator())

        add("Enabled", #selector(toggleEnabled), to: menu).state = enabled ? .on : .off
        menu.addItem(.separator())

        addSensitivity("Drag Sensitivity", #selector(setDragSensitivity), current: sensitivity.drag, to: menu)
        addSensitivity("Swipe Sensitivity", #selector(setSwipeSensitivity), current: sensitivity.swipe, to: menu)
        menu.addItem(.separator())

        let login = SMAppService.mainApp.status
        let loginTitle = login == .requiresApproval ? "Launch at Login (approve in System Settings)" : "Launch at Login"
        add(loginTitle, #selector(toggleLaunchAtLogin), to: menu).state =
            login == .enabled ? .on : login == .requiresApproval ? .mixed : .off
        menu.addItem(.separator())
        let quit = add("Quit AeroMouse", #selector(NSApplication.terminate), to: menu)
        quit.target = NSApp
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector? = nil, to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    private func addSensitivity(_ title: String, _ action: Selector, current: Sensitivity, to menu: NSMenu) {
        let submenu = NSMenu()
        for level in Sensitivity.allCases {
            let name = switch level {
            case .highest: "Highest (shortest movement)"
            case .high: "High"
            case .standard: "Default"
            case .low: "Low"
            case .lowest: "Lowest (longest movement)"
            }
            let item = add(name, action, to: submenu)
            item.representedObject = level
            item.state = level == current ? .on : .off
        }
        add(title, to: menu).submenu = submenu
    }

    // MARK: Actions

    @objc private func setDragSensitivity(_ item: NSMenuItem) {
        guard let level = item.representedObject as? Sensitivity else { return }
        sensitivity.drag = level
        applySensitivity()
    }

    @objc private func setSwipeSensitivity(_ item: NSMenuItem) {
        guard let level = item.representedObject as? Sensitivity else { return }
        sensitivity.swipe = level
        applySensitivity()
    }

    @objc private func toggleEnabled() {
        enabled.toggle()
        refresh()
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        do {
            switch service.status {
            case .enabled: try service.unregister()
            case .requiresApproval: SMAppService.openSystemSettingsLoginItems()
            default: try service.register()
            }
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }

    @objc private func openAccessibilitySettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    @objc private func openAeroSpace() {
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: AeroSpaceClient.bundleID) else { return }
        NSWorkspace.shared.openApplication(at: app, configuration: .init())
    }
}

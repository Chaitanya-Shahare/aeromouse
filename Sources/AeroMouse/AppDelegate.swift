import AeroMouseCore
import AppKit
import os
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private enum Status: String {
        case ready = "Side buttons switch workspaces"
        case off = "Turned off"
        case needsPermission = "Accessibility permission is missing"
        case tapFailed = "macOS refused the mouse listener. Quit and reopen AeroMouse"
        case noCLI = "The aerospace command was not found"
        case notRunning = "AeroSpace isn’t running"

        var needsAttention: Bool { self != .ready && self != .off }
    }

    private let log = Logger(subsystem: "com.chaitanya.aeromouse", category: "app")
    private let defaults = UserDefaults.standard
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let client = AeroSpaceClient()
    private var timer: Timer?
    private var lastError: String?
    private var cliPath: String?
    private var status: Status?

    private lazy var tap = EventTap(
        shouldSwitch: { [unowned self] point in
            status == .ready && passThrough.shouldSwitch(
                target: .at(point),
                frontmost: NSWorkspace.shared.frontmostApplication?.bundleIdentifier
            )
        },
        onSwitch: { [unowned self] direction in
            guard let cliPath else { return }
            client.switchWorkspace(direction, cli: cliPath) { [weak self] error in
                self?.lastError = error
                if let error { self?.log.error("Switch failed: \(error, privacy: .public)") }
            }
        }
    )

    // MARK: Settings

    private var enabled: Bool {
        get { defaults.object(forKey: "enabled") as? Bool ?? true }
        set { defaults.set(newValue, forKey: "enabled") }
    }

    private lazy var passThrough = defaults.stringArray(forKey: "passThroughApps").map { PassThroughList($0) } ?? PassThroughList() {
        didSet { defaults.set(passThrough.bundleIDs.sorted(), forKey: "passThroughApps") }
    }

    // MARK: Status

    func applicationDidFinishLaunching(_ notification: Notification) {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        statusItem.menu = menu

        // Shows the system prompt and adds AeroMouse to the Accessibility list.
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)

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
        log.notice("Status: \(new.rawValue, privacy: .public)")

        let symbol = new.needsAttention ? "exclamationmark.triangle" : "computermouse"
        statusItem.button?.image = NSImage(systemSymbolName: symbol, accessibilityDescription: "AeroMouse")
        statusItem.button?.appearsDisabled = new == .off
        statusItem.button?.toolTip = "AeroMouse: \(new.rawValue)"
    }

    private func currentStatus() -> Status {
        guard AXIsProcessTrusted() else {
            tap.stop()
            return .needsPermission
        }
        guard tap.start() else { return .tapFailed }
        cliPath = AeroSpaceClient.cliPath
        if !enabled { return .off }
        if cliPath == nil { return .noCLI }
        return AeroSpaceClient.isRunning ? .ready : .notRunning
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
        if let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier {
            let bundleID = PassThroughList.normalize(id)
            let name = Self.installedApp(bundleID)?.name ?? app.localizedName ?? bundleID
            let item = add("Pass Buttons Through in \(name)", #selector(toggleApp), to: menu)
            item.representedObject = bundleID
            item.state = passThrough.contains(bundleID) ? .on : .off
        }
        let apps = add("Pass-Through Apps", to: menu)
        apps.submenu = passThroughMenu()
        menu.addItem(.separator())

        let login = SMAppService.mainApp.status
        let loginTitle = login == .requiresApproval ? "Launch at Login (approve in System Settings)" : "Launch at Login"
        add(loginTitle, #selector(toggleLaunchAtLogin), to: menu).state =
            login == .enabled ? .on : login == .requiresApproval ? .mixed : .off
        menu.addItem(.separator())
        let quit = add("Quit AeroMouse", #selector(NSApplication.terminate), to: menu)
        quit.target = NSApp
    }

    private func passThroughMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        add("Click an app to remove it", to: menu).isEnabled = false
        let installed = passThrough.bundleIDs
            .compactMap { id in Self.installedApp(id).map { (id: id, name: $0.name, url: $0.url) } }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        for app in installed {
            let item = add(app.name, #selector(toggleApp), to: menu)
            item.representedObject = app.id
            item.state = .on
            let icon = NSWorkspace.shared.icon(forFile: app.url.path)
            icon.size = NSSize(width: 16, height: 16)
            item.image = icon
        }
        menu.addItem(.separator())
        add("Restore Default List", #selector(restoreDefaults), to: menu)
        return menu
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector? = nil, to menu: NSMenu) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        menu.addItem(item)
        return item
    }

    private static func installedApp(_ bundleID: String) -> (name: String, url: URL)? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID).map {
            (FileManager.default.displayName(atPath: $0.path).replacingOccurrences(of: ".app", with: ""), $0)
        }
    }

    // MARK: Actions

    @objc private func toggleEnabled() {
        enabled.toggle()
        refresh()
    }

    @objc private func toggleApp(_ item: NSMenuItem) {
        if let id = item.representedObject as? String { passThrough.toggle(id) }
    }

    @objc private func restoreDefaults() {
        passThrough = PassThroughList()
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
        guard let app = Self.installedApp(AeroSpaceClient.bundleID) else { return }
        NSWorkspace.shared.openApplication(at: app.url, configuration: .init())
    }
}

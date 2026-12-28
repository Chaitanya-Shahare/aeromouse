import Foundation

/// What is under the pointer when a side button goes down.
public enum PointerTarget: Equatable, Sendable {
    case app(bundleID: String)
    /// The bare desktop, as on an empty workspace.
    case desktop
    case unknown
}

/// Apps that use the back and forward buttons themselves.
public struct PassThroughList: Equatable, Sendable {
    public private(set) var bundleIDs: Set<String>

    public init(_ bundleIDs: some Sequence<String> = Self.defaults) {
        self.bundleIDs = Set(bundleIDs.map(Self.normalize))
    }

    public func contains(_ bundleID: String) -> Bool {
        bundleIDs.contains(Self.normalize(bundleID))
    }

    public mutating func toggle(_ bundleID: String) {
        let id = Self.normalize(bundleID)
        if bundleIDs.remove(id) == nil { bundleIDs.insert(id) }
    }

    /// The desktop always switches: Finder owns it and macOS can still call a
    /// browser frontmost on an empty workspace, which would trap the user there.
    public func shouldSwitch(target: PointerTarget, frontmost: String?) -> Bool {
        switch target {
        case .desktop: return true
        case .app(let id): return !contains(id)
        case .unknown: return frontmost.map { !contains($0) } ?? true
        }
    }

    /// Installed web apps have ids like `com.google.Chrome.app.<hash>` and follow their browser.
    public static func normalize(_ bundleID: String) -> String {
        for marker in [".app.", ".WebApp."] {
            if let range = bundleID.range(of: marker),
               webAppBrowsers.contains(String(bundleID[..<range.lowerBound])) {
                return String(bundleID[..<range.lowerBound])
            }
        }
        return bundleID
    }

    private static let webAppBrowsers: Set<String> = [
        "com.google.Chrome", "com.microsoft.edgemac", "com.brave.Browser",
        "com.vivaldi.Vivaldi", "org.chromium.Chromium", "com.apple.Safari",
    ]

    public static let defaults: [String] = [
        // Browsers
        "com.apple.Safari", "com.apple.SafariTechnologyPreview",
        "com.google.Chrome", "com.google.Chrome.canary", "org.chromium.Chromium",
        "org.mozilla.firefox", "org.mozilla.firefoxdeveloperedition",
        "com.microsoft.edgemac", "com.brave.Browser", "com.vivaldi.Vivaldi",
        "com.operasoftware.Opera", "company.thebrowser.Browser", "company.thebrowser.dia",
        "app.zen-browser.zen", "com.kagi.kagimacOS", "com.duckduckgo.macos.browser",
        // Files and editors
        "com.apple.finder",
        "com.microsoft.VSCode", "com.microsoft.VSCodeInsiders", "com.vscodium",
        "com.todesktop.230313mzl4w4u92", // Cursor
        "com.google.android.studio", "com.jetbrains.intellij", "com.jetbrains.intellij.ce",
        "com.jetbrains.pycharm", "com.jetbrains.WebStorm",
        // Chat apps with their own back/forward handling
        "com.anthropic.claudefordesktop", "com.t3tools.t3code",
    ]
}

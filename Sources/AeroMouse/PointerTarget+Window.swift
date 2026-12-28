import AeroMouseCore
import AppKit

extension PointerTarget {
    /// `point` is in AppKit screen coordinates (origin at the bottom left).
    static func at(_ point: NSPoint) -> PointerTarget {
        // Unlike a plain window-list search, this skips click-through overlays.
        let number = NSWindow.windowNumber(at: point, belowWindowWithWindowNumber: 0)
        guard number > 0,
              let windows = CGWindowListCopyWindowInfo(.optionIncludingWindow, CGWindowID(number)) as? [[CFString: Any]],
              let window = windows.first
        else { return .unknown }

        // The wallpaper and desktop icons sit below the normal window layer.
        if let layer = window[kCGWindowLayer] as? Int, layer < 0 { return .desktop }
        guard let pid = window[kCGWindowOwnerPID] as? pid_t,
              let id = NSRunningApplication(processIdentifier: pid)?.bundleIdentifier
        else { return .unknown }
        return .app(bundleID: id)
    }
}

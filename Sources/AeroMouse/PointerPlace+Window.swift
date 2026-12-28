import AeroMouseCore
import AppKit

extension PointerPlace {
    /// `point` is in Core Graphics coordinates, `appKitPoint` is the same place in AppKit's.
    static func at(_ point: CGPoint, appKitPoint: NSPoint) -> PointerPlace {
        // AppKit skips click-through windows and transparent areas.
        var last = 0
        let hits = AnySequence(AnyIterator<HitWindow> {
            last = NSWindow.windowNumber(at: appKitPoint, belowWindowWithWindowNumber: last)
            guard last > 0, let info = windowList(.optionIncludingWindow, CGWindowID(last)).first else { return nil }
            return HitWindow(layer: info[kCGWindowLayer] as? Int ?? 0, alpha: info[kCGWindowAlpha] as? Double ?? 1)
        })
        return PointerPlace(at: point, hits: hits, menuBars: menuBars())
    }

    /// WindowServer has one menu bar window per monitor, with its real height. It is off
    /// screen while the menu bar is hidden.
    private static func menuBars() -> [CGRect] {
        windowList(.optionOnScreenOnly, kCGNullWindowID).compactMap { info in
            guard info[kCGWindowLayer] as? Int == menuBarLayer,
                  info[kCGWindowOwnerName] as? String == "Window Server",
                  let bounds = info[kCGWindowBounds] as? NSDictionary
            else { return nil }
            return CGRect(dictionaryRepresentation: bounds)
        }
    }

    private static func windowList(_ options: CGWindowListOption, _ window: CGWindowID) -> [[CFString: Any]] {
        CGWindowListCopyWindowInfo(options, window) as? [[CFString: Any]] ?? []
    }
}

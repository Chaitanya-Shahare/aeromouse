import CoreGraphics

/// A window that would receive a click, as WindowServer describes it.
public struct HitWindow: Equatable, Sendable {
    public var layer: Int
    public var alpha: Double

    public init(layer: Int, alpha: Double = 1) {
        self.layer = layer
        self.alpha = alpha
    }
}

public enum PointerPlace: Equatable, Sendable {
    case menuBar, wallpaper, app

    public static let menuBarLayer = 24
    private static let statusItemLayer = 25

    /// - Parameters:
    ///   - hits: The windows under `point` that accept clicks, front to back.
    ///   - menuBars: Frames of the menu bars now on screen. A hidden menu bar has none.
    public init(at point: CGPoint, hits: some Sequence<HitWindow>, menuBars: [CGRect]) {
        let window = hits.first { $0.alpha > 0.01 }
        // Menus and popovers are above the status items, so they still count as an app.
        if menuBars.contains(where: { $0.contains(point) }), (window?.layer ?? 0) <= Self.statusItemLayer {
            self = .menuBar
        } else if let window, window.layer >= 0 {
            self = .app
        } else {
            // Finder's desktop and its icons sit below layer 0; Finder's real windows don't.
            self = .wallpaper
        }
    }
}

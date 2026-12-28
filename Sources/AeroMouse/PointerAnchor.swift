import CoreGraphics
import Foundation

/// Keeps the pointer where the user has it during a switch.
///
/// AeroSpace's `move-mouse` callbacks would take it off the menu bar or wallpaper, and
/// the next side-button press would go to an app instead. Ordinary movement is left alone:
/// only a jump too long for a hand to make between two samples is undone.
final class PointerAnchor {
    private static let jump: CGFloat = 150
    private let timer = DispatchSource.makeTimerSource(queue: DispatchQueue(label: "pointer-anchor", qos: .userInteractive))

    init() {
        var last = Self.location
        timer.schedule(deadline: .now(), repeating: .milliseconds(5), leeway: .milliseconds(1))
        timer.setEventHandler {
            guard let from = last, let now = Self.location else { return }
            if hypot(now.x - from.x, now.y - from.y) > Self.jump {
                CGWarpMouseCursorPosition(from)
                // Otherwise macOS ignores the mouse for a moment after a warp.
                CGAssociateMouseAndMouseCursorPosition(1)
            } else {
                last = now
            }
        }
        timer.resume()
    }

    func release() { timer.cancel() }

    private static var location: CGPoint? { CGEvent(source: nil)?.location }
}

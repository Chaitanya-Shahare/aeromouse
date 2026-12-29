import AeroMouseCore
import AppKit

/// Reads trackpad touches from gesture events with public AppKit API. It only listens,
/// so it can't delay or block a gesture.
final class SwipeTap {
    private let onSwipe: (Direction, CGPoint) -> Void
    private let onTouchesLost: () -> Void
    private var swipe = SwipeGesture()
    private var emptyEvents = 0
    /// Touches worked before, or the Mac slept since. Otherwise they may never come,
    /// as with a mouse that has a touch surface.
    private var touchesExpected = false
    private var wakeObserver: NSObjectProtocol?
    private var tap: EventTap!

    init(onSwipe: @escaping (Direction, CGPoint) -> Void, onTouchesLost: @escaping () -> Void) {
        self.onSwipe = onSwipe
        self.onTouchesLost = onTouchesLost
        tap = EventTap(
            [CGEventType(rawValue: UInt32(NSEvent.EventType.gesture.rawValue))!],
            options: .listenOnly, runLoop: CFRunLoopGetMain(),
            onRecover: { [unowned self] in swipe = SwipeGesture(threshold: swipe.threshold) },
            handler: { [unowned self] _, _, event in
                handle(event)
                return event
            }
        )
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.touchesExpected = true }
    }

    func start() -> Bool { tap.start() }
    func stop() { tap.stop() }
    func setThreshold(_ threshold: CGFloat) { swipe.threshold = threshold }

    private func handle(_ event: CGEvent) {
        // Reading the position of a direct touch, such as on a touchscreen, throws.
        guard let touches = NSEvent(cgEvent: event)?.allTouches().filter({ $0.type == .indirect }) else { return }
        // Some gesture events carry no touches. That doesn't mean that the fingers lifted.
        guard !touches.isEmpty else {
            emptyEvents += 1
            if emptyEvents >= Self.lostTouches, touchesExpected {
                touchesExpected = false
                onTouchesLost()
            }
            return
        }
        emptyEvents = 0
        touchesExpected = true

        var fingers: [AnyHashable: CGPoint] = [:]
        for touch in touches where !touch.isResting && touch.phase != .ended && touch.phase != .cancelled {
            guard let id = touch.identity as? NSObject else { continue }
            fingers[id] = CGPoint(
                x: touch.normalizedPosition.x * touch.deviceSize.width,
                y: touch.normalizedPosition.y * touch.deviceSize.height)
        }
        if let direction = swipe.update(fingers) { onSwipe(direction, event.location) }
    }

    /// A second or two of trackpad use without a single touch.
    private static let lostTouches = 150
}

import AeroMouseCore
import AppKit

/// Feeds left and right button events to `DragGesture`, on its own thread so that
/// a busy menu or alert can't delay ordinary clicks.
final class GestureTap {
    /// How long the first press waits for the other button. Most controls act on release,
    /// so this only delays press effects such as highlights and context menus.
    private static let holdTime: CFTimeInterval = 0.08
    /// Marks a press we post ourselves, so the tap lets it through.
    private static let ownEvent: Int64 = 0x6165_726F

    private let canStart: () -> Bool
    private let onSwitch: (DragGesture.Switch) -> Void
    private let runLoop: CFRunLoop
    private var tap: EventTap!

    // Used only on the tap's thread.
    private var gesture = DragGesture()
    private var press: CGEvent?
    private var holdTimer: CFRunLoopTimer?

    init(canStart: @escaping () -> Bool, onSwitch: @escaping (DragGesture.Switch) -> Void) {
        self.canStart = canStart
        self.onSwitch = onSwitch
        runLoop = Self.startThread()
        tap = EventTap(
            [.leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp, .rightMouseDragged],
            runLoop: runLoop,
            onRecover: { [unowned self] in recover() },
            handler: { [unowned self] in handle($0, $1, $2) }
        )
    }

    func start() -> Bool { tap.start() }
    func stop() { tap.stop() }

    func setThreshold(_ threshold: CGFloat) {
        CFRunLoopPerformBlock(runLoop, CFRunLoopMode.commonModes.rawValue) { [weak self] in
            self?.gesture.threshold = threshold
        }
        CFRunLoopWakeUp(runLoop)
    }

    private static func startThread() -> CFRunLoop {
        var runLoop: CFRunLoop!
        let ready = DispatchSemaphore(value: 0)
        let thread = Thread {
            runLoop = CFRunLoopGetCurrent()
            // A run loop without sources exits at once.
            RunLoop.current.add(NSMachPort(), forMode: .common)
            ready.signal()
            while true { CFRunLoopRun() }
        }
        thread.name = "gesture-tap"
        thread.qualityOfService = .userInteractive
        thread.start()
        ready.wait()
        return runLoop
    }

    private func handle(_ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent) -> CGEvent? {
        if event.getIntegerValueField(.eventSourceUserData) == Self.ownEvent { return event }

        let output: DragGesture.Output
        switch type {
        case .leftMouseDown, .rightMouseDown:
            output = gesture.down(type == .leftMouseDown ? .left : .right, at: event.location, canStart: canStart())
            if gesture.isHoldingBack { press = event.copy() }
        case .leftMouseUp: output = gesture.up(.left)
        case .rightMouseUp: output = gesture.up(.right)
        default:
            let delta = CGVector(
                dx: event.getDoubleValueField(.mouseEventDeltaX), dy: event.getDoubleValueField(.mouseEventDeltaY))
            output = gesture.dragged(to: event.location, delta: delta)
        }
        updateHoldTimer()

        if output.deliversPress { press?.tapPostEvent(proxy) }
        if let change = output.switchTo { onSwitch(change) }

        switch output.event {
        case .pass: return event
        case .swallow: return nil
        case .passAsMove:
            event.type = .mouseMoved
            return event
        }
    }

    private func updateHoldTimer() {
        guard gesture.isHoldingBack else {
            if let holdTimer { CFRunLoopTimerInvalidate(holdTimer) }
            holdTimer = nil
            return
        }
        guard holdTimer == nil else { return }
        holdTimer = CFRunLoopTimerCreateWithHandler(nil, CFAbsoluteTimeGetCurrent() + Self.holdTime, 0, 0, 0) { [weak self] _ in
            guard let self else { return }
            holdTimer = nil
            if gesture.holdExpired() { postPress() }
        }
        CFRunLoopAddTimer(runLoop, holdTimer, .commonModes)
    }

    private func recover() {
        var pressed: Set<MouseButton> = []
        if CGEventSource.buttonState(.hidSystemState, button: .left) { pressed.insert(.left) }
        if CGEventSource.buttonState(.hidSystemState, button: .right) { pressed.insert(.right) }
        if gesture.recover(pressed: pressed) { postPress() }
        updateHoldTimer()
    }

    private func postPress() {
        press?.setIntegerValueField(.eventSourceUserData, value: Self.ownEvent)
        press?.post(tap: .cgSessionEventTap)
    }
}

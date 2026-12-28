import AeroMouseCore
import AppKit

/// Listens for side-button clicks. The callback runs on the main thread and must return fast.
final class EventTap {
    private let shouldSwitch: (NSPoint) -> Bool
    private let onSwitch: (Direction) -> Void
    private var tracker = ButtonTracker()
    private var port: CFMachPort?
    private var source: CFRunLoopSource?

    init(shouldSwitch: @escaping (NSPoint) -> Bool, onSwitch: @escaping (Direction) -> Void) {
        self.shouldSwitch = shouldSwitch
        self.onSwitch = onSwitch
    }

    var isRunning: Bool { port != nil }

    /// Fails without the Accessibility permission.
    func start() -> Bool {
        if isRunning { return true }
        let mask = CGEventMask(1 << CGEventType.otherMouseDown.rawValue | 1 << CGEventType.otherMouseUp.rawValue)
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
            callback: { _, type, event, context in
                let tap = Unmanaged<EventTap>.fromOpaque(context!).takeUnretainedValue()
                return tap.handle(type, event) ? Unmanaged.passUnretained(event) : nil
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        let source = CFMachPortCreateRunLoopSource(nil, port, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        self.port = port
        self.source = source
        return true
    }

    func stop() {
        guard let port else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        CFMachPortInvalidate(port)
        self.port = nil
        source = nil
        tracker = ButtonTracker()
    }

    /// Returns whether the event should reach the app.
    private func handle(_ type: CGEventType, _ event: CGEvent) -> Bool {
        let phase: ButtonPhase
        switch type {
        case .otherMouseDown: phase = .down
        case .otherMouseUp: phase = .up
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let port { CGEvent.tapEnable(tap: port, enable: true) }
            return true
        default: return true
        }

        let button = Int(event.getIntegerValueField(.mouseEventButtonNumber))
        switch tracker.handle(phase, button: button, shouldSwitch: { shouldSwitch(event.unflippedLocation) }) {
        case .passThrough: return true
        case .swallow: return false
        case .swallowAndSwitch(let direction):
            onSwitch(direction)
            return false
        }
    }
}

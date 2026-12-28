import AppKit

/// An event tap that recovers when macOS disables it. The callback must return fast.
final class EventTap {
    /// Returns the event to deliver, or nil to swallow it.
    typealias Handler = (CGEventTapProxy, CGEventType, CGEvent) -> CGEvent?

    private let mask: CGEventMask
    private let options: CGEventTapOptions
    private let runLoop: CFRunLoop
    private let handler: Handler
    private let onRecover: () -> Void
    private var port: CFMachPort?

    init(
        _ types: [CGEventType], options: CGEventTapOptions = .defaultTap, runLoop: CFRunLoop,
        onRecover: @escaping () -> Void = {}, handler: @escaping Handler
    ) {
        self.options = options
        mask = types.reduce(0) { $0 | 1 << $1.rawValue }
        self.runLoop = runLoop
        self.onRecover = onRecover
        self.handler = handler
    }

    /// Fails without the Accessibility permission. Safe to call again: it also re-enables
    /// a tap that macOS turned off without telling us.
    func start() -> Bool {
        if let port {
            if !CGEvent.tapIsEnabled(tap: port) { CGEvent.tapEnable(tap: port, enable: true) }
            return true
        }
        guard let port = CGEvent.tapCreate(
            tap: .cgSessionEventTap, place: .headInsertEventTap, options: options, eventsOfInterest: mask,
            callback: { proxy, type, event, context in
                let tap = Unmanaged<EventTap>.fromOpaque(context!).takeUnretainedValue()
                return tap.handle(proxy, type, event).map(Unmanaged.passUnretained)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else { return false }
        self.port = port
        CFRunLoopAddSource(runLoop, CFMachPortCreateRunLoopSource(nil, port, 0), .commonModes)
        CFRunLoopWakeUp(runLoop)
        return true
    }

    func stop() {
        guard let port else { return }
        CGEvent.tapEnable(tap: port, enable: false)
        CFMachPortInvalidate(port) // also removes its run loop source
        self.port = nil
    }

    private func handle(_ proxy: CGEventTapProxy, _ type: CGEventType, _ event: CGEvent) -> CGEvent? {
        guard type == .tapDisabledByTimeout || type == .tapDisabledByUserInput else {
            return handler(proxy, type, event)
        }
        // Without the permission, an enabled tap would block clicks.
        if AXIsProcessTrusted(), let port {
            CGEvent.tapEnable(tap: port, enable: true)
            onRecover()
        }
        return event
    }
}

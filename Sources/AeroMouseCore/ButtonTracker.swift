public enum Direction: Equatable, Sendable {
    case next, previous

    /// CGEvent button numbers count from 0: left, right, middle, back (3), forward (4).
    public init?(buttonNumber: Int) {
        switch buttonNumber {
        case 3: self = .previous
        case 4: self = .next
        default: return nil
        }
    }
}

public enum ButtonPhase: Sendable {
    case down, up
}

public enum ButtonDecision: Equatable, Sendable {
    case passThrough
    case swallow
    case swallowAndSwitch(Direction)
}

/// Decides what happens to each side-button event, and keeps every button-up
/// with its button-down so an app never sees half a click.
public struct ButtonTracker {
    private var swallowed: Set<Int> = []

    public init() {}

    /// `shouldSwitch` runs only for a side-button press, because finding the app
    /// under the pointer is too slow to do for every event.
    public mutating func handle(_ phase: ButtonPhase, button: Int, shouldSwitch: () -> Bool) -> ButtonDecision {
        guard let direction = Direction(buttonNumber: button) else { return .passThrough }
        switch phase {
        case .down:
            // A leftover entry means the up was lost while the tap was disabled.
            swallowed.remove(button)
            guard shouldSwitch() else { return .passThrough }
            swallowed.insert(button)
            return .swallowAndSwitch(direction)
        case .up:
            return swallowed.remove(button) == nil ? .passThrough : .swallow
        }
    }
}

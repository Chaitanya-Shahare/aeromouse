import CoreGraphics

public enum MouseButton: Hashable, Sendable {
    case left, right
}

/// Recognises "hold left and right, then drag sideways" without disturbing ordinary clicks.
///
/// The first press is held back until the other button joins. If the button is released,
/// moves, or waits too long, the press is delivered and everything stays ordinary. Nothing
/// can be undone once an app has seen a press: even a release far off screen still clicks
/// buttons, selects text and moves windows.
public struct DragGesture {
    public enum Disposition: Equatable, Sendable {
        case pass, swallow
        /// Deliver a drag as plain pointer movement, because the app sees no button down.
        case passAsMove
    }

    public struct Switch: Equatable, Sendable {
        public let direction: Direction
        /// Where the first button went down. This picks the monitor.
        public let origin: CGPoint

        public init(direction: Direction, origin: CGPoint) {
            self.direction = direction
            self.origin = origin
        }
    }

    public struct Output: Equatable, Sendable {
        public var event: Disposition
        /// Deliver the held-back press before `event`.
        public var deliversPress: Bool
        public var switchTo: Switch?

        public init(_ event: Disposition, deliversPress: Bool = false, switchTo: Switch? = nil) {
            self.event = event
            self.deliversPress = deliversPress
            self.switchTo = switchTo
        }
    }

    /// Movement after which a held-back press becomes an ordinary drag.
    public static let slop: CGFloat = 6
    /// Horizontal movement must be at least this many times the vertical movement.
    public static let steepness: CGFloat = 2

    private enum State {
        case idle
        case heldBack(CGPoint)
        /// An ordinary click or drag; no gesture until every button is up.
        case ordinary
        /// `spent` once it has switched or a button was released.
        case gesture(origin: CGPoint, travel: CGVector, spent: Bool)
    }

    private var state = State.idle
    private var held: Set<MouseButton> = []
    /// How far to drag before it switches.
    public var threshold: CGFloat

    public init(threshold: CGFloat = Sensitivity.standard.dragDistance) { self.threshold = threshold }

    /// Call `holdExpired()` shortly after this becomes true.
    public var isHoldingBack: Bool {
        if case .heldBack = state { true } else { false }
    }

    public mutating func down(_ button: MouseButton, at point: CGPoint, canStart: Bool) -> Output {
        if held.contains(button) {
            // Its release was lost while the tap was disabled.
            held.remove(button)
            state = held.isEmpty ? .idle : .ordinary
        }
        held.insert(button)

        switch state {
        case .gesture:
            return Output(.swallow)
        case .heldBack(let origin):
            state = .gesture(origin: origin, travel: .zero, spent: false)
            return Output(.swallow)
        case .idle where canStart:
            state = .heldBack(point)
            return Output(.swallow)
        default:
            state = .ordinary
            return Output(.pass)
        }
    }

    public mutating func up(_ button: MouseButton) -> Output {
        held.remove(button)
        defer { if held.isEmpty { state = .idle } }
        switch state {
        case .gesture(let origin, let travel, _):
            state = .gesture(origin: origin, travel: travel, spent: true)
            return Output(.swallow)
        case .heldBack:
            return Output(.pass, deliversPress: true)
        default:
            return Output(.pass)
        }
    }

    /// `delta` keeps growing at the edge of the screen, where `point` stops.
    public mutating func dragged(to point: CGPoint, delta: CGVector) -> Output {
        switch state {
        case .idle, .ordinary:
            return Output(.pass)
        case .heldBack(let start):
            guard hypot(point.x - start.x, point.y - start.y) > Self.slop else { return Output(.passAsMove) }
            state = .ordinary
            return Output(.pass, deliversPress: true)
        case .gesture(_, _, spent: true):
            return Output(.passAsMove)
        case .gesture(let origin, var travel, spent: false):
            travel.dx += delta.dx
            travel.dy += delta.dy
            let fires = abs(travel.dx) >= threshold && abs(travel.dx) >= Self.steepness * abs(travel.dy)
            state = .gesture(origin: origin, travel: travel, spent: fires)
            // Like swiping content: moving left brings in the workspace on the right.
            let direction: Direction = travel.dx < 0 ? .next : .previous
            return Output(.passAsMove, switchTo: fires ? Switch(direction: direction, origin: origin) : nil)
        }
    }

    /// The other button did not follow in time. Returns whether to deliver the press.
    public mutating func holdExpired() -> Bool {
        guard isHoldingBack else { return false }
        state = .ordinary
        return true
    }

    /// Call after macOS disabled the tap, with the buttons that are really down.
    /// Returns whether to deliver the held-back press.
    public mutating func recover(pressed: Set<MouseButton>) -> Bool {
        defer { if held.isEmpty { state = .idle } }
        switch state {
        case .gesture(let origin, let travel, _):
            held.formIntersection(pressed)
            state = .gesture(origin: origin, travel: travel, spent: true)
            return false
        case .heldBack where !held.isDisjoint(with: pressed):
            return holdExpired()
        default:
            held = pressed
            state = .ordinary
            return false
        }
    }
}

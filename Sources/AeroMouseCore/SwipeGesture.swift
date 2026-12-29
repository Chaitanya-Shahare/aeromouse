import CoreGraphics

/// Recognises a horizontal three-finger swipe from the fingers on a trackpad.
public struct SwipeGesture {
    public static let fingers = 3
    /// Horizontal movement must be at least this many times the vertical movement.
    public static let steepness: CGFloat = 2
    /// A finger that moved this far before all three were down belongs to another gesture, such as a scroll.
    public static let slop: CGFloat = 12
    /// A mostly vertical movement this long rules the swipe out, at every sensitivity.
    public static let verticalLimit: CGFloat = 25

    private enum State {
        /// Fewer than three fingers so far, with the place where each landed.
        case landing([AnyHashable: CGPoint])
        case swiping([AnyHashable: CGPoint])
        /// Switched or ruled out. Nothing more until every finger lifts.
        case spent(Set<AnyHashable>)
    }

    private var state = State.landing([:])

    /// How far the fingers must move together, in points (72 per inch on the trackpad).
    public var threshold: CGFloat

    public init(threshold: CGFloat = Sensitivity.standard.swipeDistance) { self.threshold = threshold }

    /// `touches` holds every finger now on the trackpad with its position in points, y up.
    /// It is empty once all fingers lifted. Returns a direction when the swipe is complete.
    public mutating func update(_ touches: [AnyHashable: CGPoint]) -> Direction? {
        let ids = Set(touches.keys)
        // No finger in common means that the previous fingers lifted unnoticed.
        if ids.isDisjoint(with: known) { state = .landing([:]) }

        switch state {
        case .spent:
            state = .spent(ids)
        case .landing(var starts):
            let lifted = starts.keys.contains { touches[$0] == nil }
            starts.merge(touches) { first, _ in first }
            let moved = touches.contains { id, now in
                hypot(now.x - starts[id]!.x, now.y - starts[id]!.y) > Self.slop
            }
            if lifted || moved || ids.count > Self.fingers {
                state = .spent(ids)
            } else {
                state = ids.count == Self.fingers ? .swiping(touches) : .landing(starts)
            }
        case .swiping(let starts):
            guard ids == Set(starts.keys) else {
                state = .spent(ids)
                return nil
            }
            let moves = touches.map { id, now in CGVector(dx: now.x - starts[id]!.x, dy: now.y - starts[id]!.y) }
            let dx = moves.map(\.dx).reduce(0, +) / CGFloat(moves.count)
            let dy = moves.map(\.dy).reduce(0, +) / CGFloat(moves.count)
            if abs(dy) >= Self.verticalLimit, abs(dy) > abs(dx) {
                state = .spent(ids)
            } else if abs(dx) >= threshold, abs(dx) >= Self.steepness * abs(dy),
                      // In a pinch or with a resting finger, the fingers don't move together.
                      moves.allSatisfy({ $0.dx / dx >= 0.5 }) {
                state = .spent(ids)
                return dx < 0 ? .next : .previous
            }
        }
        return nil
    }

    private var known: Set<AnyHashable> {
        switch state {
        case .landing(let starts), .swiping(let starts): Set(starts.keys)
        case .spent(let ids): ids
        }
    }
}

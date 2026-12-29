import Foundation

/// How little movement switches a workspace. A higher level needs less.
public enum Sensitivity: String, CaseIterable, Sendable {
    case highest, high, standard, low, lowest

    /// How far to drag, in points on the screen. Even the shortest is well beyond the
    /// jitter of pressing both buttons.
    public var dragDistance: CGFloat {
        switch self {
        case .highest: 20
        case .high: 30
        case .standard: 50
        case .low: 90
        case .lowest: 150
        }
    }

    /// How far to swipe, in points on the trackpad (72 per inch): about 9, 12, 18, 25 and
    /// 35 mm. The shortest is twice `SwipeGesture.slop`; the longest still fits on a small trackpad.
    public var swipeDistance: CGFloat {
        switch self {
        case .highest: 25
        case .high: 35
        case .standard: 50
        case .low: 70
        case .lowest: 100
        }
    }
}

/// The saved sensitivity of each gesture. A missing or unknown value means `.standard`.
public struct SensitivitySettings {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults) { self.defaults = defaults }

    public var drag: Sensitivity {
        get { load("dragSensitivity") }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "dragSensitivity") }
    }

    public var swipe: Sensitivity {
        get { load("swipeSensitivity") }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "swipeSensitivity") }
    }

    private func load(_ key: String) -> Sensitivity {
        defaults.string(forKey: key).flatMap(Sensitivity.init) ?? .standard
    }
}

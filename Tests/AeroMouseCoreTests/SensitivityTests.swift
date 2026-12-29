import AeroMouseCore
import XCTest

final class SensitivityTests: XCTestCase {
    private let suite = "AeroMouseCoreTests.Sensitivity"
    private var defaults: UserDefaults!

    override func setUp() {
        defaults = UserDefaults(suiteName: suite)
        defaults.removePersistentDomain(forName: suite)
    }

    override func tearDown() { defaults.removePersistentDomain(forName: suite) }

    // MARK: Distances

    func testDistances() {
        XCTAssertEqual(Sensitivity.allCases, [.highest, .high, .standard, .low, .lowest])
        XCTAssertEqual(Sensitivity.allCases.map(\.dragDistance), [20, 30, 50, 90, 150])
        XCTAssertEqual(Sensitivity.allCases.map(\.swipeDistance), [25, 35, 50, 70, 100])
        XCTAssertEqual(DragGesture().threshold, 50)
        XCTAssertEqual(SwipeGesture().threshold, 50)
    }

    // MARK: Drag

    private func pressBoth(_ gesture: inout DragGesture) {
        _ = gesture.down(.left, at: .zero, canStart: true)
        _ = gesture.down(.right, at: .zero, canStart: true)
    }

    private func releaseBoth(_ gesture: inout DragGesture) {
        _ = gesture.up(.left)
        _ = gesture.up(.right)
    }

    private func drag(_ gesture: inout DragGesture, _ dx: CGFloat, _ dy: CGFloat = 0) -> Direction? {
        gesture.dragged(to: CGPoint(x: dx, y: dy), delta: CGVector(dx: dx, dy: dy)).switchTo?.direction
    }

    func testDragAtEveryLevel() {
        for level in Sensitivity.allCases {
            for (sign, direction) in [(CGFloat(-1), Direction.next), (1, .previous)] {
                var gesture = DragGesture(threshold: level.dragDistance)
                pressBoth(&gesture)
                XCTAssertNil(drag(&gesture, sign * (level.dragDistance - 1)), "\(level)")
                XCTAssertEqual(drag(&gesture, sign * 2), direction, "\(level)")
                XCTAssertNil(drag(&gesture, sign * 500), "\(level): one switch per gesture")
            }
        }
    }

    func testDragMustBeMostlyHorizontalAtEveryLevel() {
        for level in Sensitivity.allCases {
            var gesture = DragGesture(threshold: level.dragDistance)
            pressBoth(&gesture)
            let dx = level.dragDistance + 1
            XCTAssertNil(drag(&gesture, dx, dx * 0.6), "\(level)")
        }
    }

    func testClicksNeverSwitchAtTheHighestLevel() {
        var gesture = DragGesture(threshold: Sensitivity.highest.dragDistance)
        for button in [MouseButton.left, .right] {
            // One button never switches, however far it moves.
            _ = gesture.down(button, at: .zero, canStart: true)
            XCTAssertNil(drag(&gesture, 3))
            XCTAssertNil(drag(&gesture, 500))
            XCTAssertNil(gesture.up(button).switchTo)
        }
        // Pressing both, with twice the movement that a click may have.
        pressBoth(&gesture)
        XCTAssertNil(drag(&gesture, 2 * DragGesture.slop))
        releaseBoth(&gesture)
    }

    func testChangingTheDragLevel() {
        var gesture = DragGesture()
        gesture.threshold = Sensitivity.highest.dragDistance
        pressBoth(&gesture)
        XCTAssertEqual(drag(&gesture, -21), .next)
        releaseBoth(&gesture)
        gesture.threshold = Sensitivity.lowest.dragDistance
        pressBoth(&gesture)
        XCTAssertNil(drag(&gesture, -149))
        XCTAssertEqual(drag(&gesture, -2), .next)
    }

    // MARK: Swipe

    private func touch(_ swipe: inout SwipeGesture, _ fingers: Int = 3, dx: CGFloat = 0, dy: CGFloat = 0) -> Direction? {
        swipe.update(Dictionary(uniqueKeysWithValues: (0..<fingers).map { id in
            (AnyHashable(id), CGPoint(x: 100 + 60 * CGFloat(id) + dx, y: 100 + dy))
        }))
    }

    func testSwipeAtEveryLevel() {
        for level in Sensitivity.allCases {
            for (sign, direction) in [(CGFloat(-1), Direction.next), (1, .previous)] {
                var swipe = SwipeGesture(threshold: level.swipeDistance)
                _ = touch(&swipe)
                XCTAssertNil(touch(&swipe, dx: sign * (level.swipeDistance - 1)), "\(level)")
                XCTAssertEqual(touch(&swipe, dx: sign * (level.swipeDistance + 1)), direction, "\(level)")
                XCTAssertNil(touch(&swipe, dx: sign * 500), "\(level): one switch per gesture")
            }
        }
    }

    func testSwipeMustBeMostlyHorizontalAtEveryLevel() {
        for level in Sensitivity.allCases {
            var swipe = SwipeGesture(threshold: level.swipeDistance)
            _ = touch(&swipe)
            let dx = level.swipeDistance + 1
            XCTAssertNil(touch(&swipe, dx: dx, dy: dx * 0.6), "\(level)")

            swipe = SwipeGesture(threshold: level.swipeDistance)
            _ = touch(&swipe)
            XCTAssertNil(touch(&swipe, dy: SwipeGesture.verticalLimit), "\(level)")
            XCTAssertNil(touch(&swipe, dx: 500, dy: SwipeGesture.verticalLimit), "\(level): ruled out")
        }
    }

    func testScrollsAndRestingFingersNeverSwitchAtTheHighestLevel() {
        let threshold = Sensitivity.highest.swipeDistance
        var swipe = SwipeGesture(threshold: threshold)
        _ = touch(&swipe, 2)
        XCTAssertNil(touch(&swipe, 2, dx: 500), "two-finger scroll")

        swipe = SwipeGesture(threshold: threshold)
        _ = touch(&swipe, 2)
        _ = touch(&swipe, 2, dx: SwipeGesture.slop + 1)
        _ = touch(&swipe, 3, dx: SwipeGesture.slop + 1)
        XCTAssertNil(touch(&swipe, 3, dx: 500), "third finger lands during a scroll")

        swipe = SwipeGesture(threshold: threshold)
        _ = touch(&swipe)
        XCTAssertNil(touch(&swipe, dx: SwipeGesture.slop), "three resting fingers that drift")

        swipe = SwipeGesture(threshold: threshold)
        _ = touch(&swipe)
        XCTAssertNil(swipe.update([
            0: CGPoint(x: 100, y: 100), 1: CGPoint(x: 260, y: 100), 2: CGPoint(x: 320, y: 100),
        ]), "scroll with a resting third finger")
    }

    func testChangingTheSwipeLevel() {
        var swipe = SwipeGesture()
        swipe.threshold = Sensitivity.highest.swipeDistance
        _ = touch(&swipe)
        XCTAssertEqual(touch(&swipe, dx: -26), .next)
        _ = touch(&swipe, 0)
        swipe.threshold = Sensitivity.lowest.swipeDistance
        _ = touch(&swipe)
        XCTAssertNil(touch(&swipe, dx: -99))
        XCTAssertEqual(touch(&swipe, dx: -101), .next)
    }

    // MARK: Saving

    func testStandardUntilChanged() {
        let settings = SensitivitySettings(defaults: defaults)
        XCTAssertEqual(settings.drag, .standard)
        XCTAssertEqual(settings.swipe, .standard)
    }

    func testEveryLevelIsSavedSeparatelyForEachGesture() {
        for level in Sensitivity.allCases {
            SensitivitySettings(defaults: defaults).drag = level
            SensitivitySettings(defaults: defaults).swipe = .low
            let reloaded = SensitivitySettings(defaults: UserDefaults(suiteName: suite)!)
            XCTAssertEqual(reloaded.drag, level)
            XCTAssertEqual(reloaded.swipe, .low)
        }
    }

    func testUnknownSavedValuesFallBackToStandard() {
        let settings = SensitivitySettings(defaults: defaults)
        for value in ["extreme", "", 7, ["high"]] as [Any] {
            defaults.set(value, forKey: "dragSensitivity")
            defaults.set(value, forKey: "swipeSensitivity")
            XCTAssertEqual(settings.drag, .standard)
            XCTAssertEqual(settings.swipe, .standard)
        }
    }
}

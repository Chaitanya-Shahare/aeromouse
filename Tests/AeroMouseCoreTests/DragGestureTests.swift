import AeroMouseCore
import XCTest

final class DragGestureTests: XCTestCase {
    private typealias Output = DragGesture.Output
    private let start = CGPoint(x: 500, y: 300)
    private var gesture = DragGesture()

    override func setUp() { gesture = DragGesture() }

    private func down(_ button: MouseButton, canStart: Bool = true) -> Output {
        gesture.down(button, at: start, canStart: canStart)
    }

    private func drag(_ dx: CGFloat, _ dy: CGFloat = 0) -> Output {
        gesture.dragged(to: CGPoint(x: start.x + dx, y: start.y + dy), delta: CGVector(dx: dx, dy: dy))
    }

    private func fired(_ direction: Direction) -> Output {
        Output(.passAsMove, switchTo: .init(direction: direction, origin: start))
    }

    // MARK: Gesture

    func testEitherPressOrderNeverReachesTheApp() {
        for (first, second) in [(MouseButton.left, MouseButton.right), (.right, .left)] {
            gesture = DragGesture()
            XCTAssertEqual(down(first), Output(.swallow))
            XCTAssertTrue(gesture.isHoldingBack)
            XCTAssertEqual(drag(-3), Output(.passAsMove))
            XCTAssertEqual(down(second), Output(.swallow))
            XCTAssertFalse(gesture.isHoldingBack)
            XCTAssertFalse(gesture.holdExpired())
            XCTAssertEqual(drag(-60), fired(.next))
        }
    }

    func testMovingRightGoesToThePreviousWorkspace() {
        _ = down(.right)
        _ = down(.left)
        XCTAssertEqual(drag(60), fired(.previous))
    }

    func testBothReleaseOrdersAreSwallowedAndNextClickIsOrdinary() {
        for (first, second) in [(MouseButton.left, MouseButton.right), (.right, .left)] {
            for (firstUp, secondUp) in [(MouseButton.left, MouseButton.right), (.right, .left)] {
                _ = down(first)
                _ = down(second)
                XCTAssertEqual(gesture.up(firstUp), Output(.swallow))
                XCTAssertEqual(drag(-80), Output(.passAsMove), "must not switch with one button")
                XCTAssertEqual(gesture.up(secondUp), Output(.swallow))
                XCTAssertEqual(down(.left), Output(.swallow))
                XCTAssertEqual(gesture.up(.left), Output(.pass, deliversPress: true))
            }
        }
    }

    func testThresholdAddsUpAcrossEvents() {
        _ = down(.left)
        _ = down(.right)
        XCTAssertEqual(drag(-25), Output(.passAsMove))
        XCTAssertEqual(drag(-24), Output(.passAsMove))
        XCTAssertEqual(drag(-1), fired(.next))
    }

    func testVerticalAndDiagonalMovementDoesNotSwitch() {
        _ = down(.left)
        _ = down(.right)
        XCTAssertEqual(drag(0, 200), Output(.passAsMove))
        XCTAssertEqual(drag(-100), Output(.passAsMove))
    }

    func testOneSwitchPerGesture() {
        _ = down(.left)
        _ = down(.right)
        XCTAssertEqual(drag(-60), fired(.next))
        XCTAssertEqual(drag(-60), Output(.passAsMove))
        XCTAssertEqual(drag(300), Output(.passAsMove))
        _ = gesture.up(.right)
        XCTAssertEqual(down(.right), Output(.swallow), "left is still held")
        XCTAssertEqual(drag(-60), Output(.passAsMove))
        _ = gesture.up(.right)
        _ = gesture.up(.left)
        _ = down(.left)
        _ = down(.right)
        XCTAssertEqual(drag(-60), fired(.next))
    }

    // MARK: Ordinary use

    func testQuickClickIsDeliveredInOrder() {
        for button in [MouseButton.left, .right] {
            XCTAssertEqual(down(button), Output(.swallow))
            XCTAssertEqual(drag(2), Output(.passAsMove))
            XCTAssertEqual(gesture.up(button), Output(.pass, deliversPress: true))
            XCTAssertFalse(gesture.holdExpired())
        }
    }

    func testHeldClickIsDeliveredAfterTheWait() {
        for (button, other) in [(MouseButton.left, MouseButton.right), (.right, .left)] {
            _ = down(button)
            XCTAssertTrue(gesture.holdExpired())
            XCTAssertEqual(down(other), Output(.pass), "too late for a gesture")
            XCTAssertEqual(drag(-80), Output(.pass))
            XCTAssertEqual(gesture.up(other), Output(.pass))
            XCTAssertEqual(gesture.up(button), Output(.pass))
        }
    }

    func testDragIsDeliveredAsSoonAsItMoves() {
        for (button, other) in [(MouseButton.left, MouseButton.right), (.right, .left)] {
            _ = down(button)
            XCTAssertEqual(drag(10), Output(.pass, deliversPress: true))
            XCTAssertEqual(drag(80), Output(.pass))
            XCTAssertEqual(down(other), Output(.pass), "a drag in progress is never taken over")
            XCTAssertEqual(drag(-80), Output(.pass))
            XCTAssertEqual(gesture.up(other), Output(.pass))
            XCTAssertEqual(gesture.up(button), Output(.pass))
        }
    }

    func testNothingChangesWhenSwitchingIsUnavailable() {
        XCTAssertEqual(down(.right, canStart: false), Output(.pass))
        XCTAssertEqual(down(.left, canStart: false), Output(.pass))
        XCTAssertEqual(drag(-80), Output(.pass))
        XCTAssertEqual(gesture.up(.left), Output(.pass))
        XCTAssertEqual(gesture.up(.right), Output(.pass))
    }

    // MARK: Tap disabled

    func testDisabledMidGestureWithButtonsStillDown() {
        _ = down(.left)
        _ = down(.right)
        XCTAssertFalse(gesture.recover(pressed: [.left, .right]))
        XCTAssertEqual(drag(-80), Output(.passAsMove), "the gesture is over")
        XCTAssertEqual(gesture.up(.left), Output(.swallow))
        XCTAssertEqual(gesture.up(.right), Output(.swallow))
    }

    func testDisabledMidGestureWithButtonsReleased() {
        _ = down(.left)
        _ = down(.right)
        XCTAssertFalse(gesture.recover(pressed: []))
        XCTAssertEqual(down(.left), Output(.swallow))
        XCTAssertEqual(gesture.up(.left), Output(.pass, deliversPress: true))
    }

    func testDisabledWhileHoldingBack() {
        _ = down(.right)
        XCTAssertTrue(gesture.recover(pressed: [.right]))
        XCTAssertEqual(gesture.up(.right), Output(.pass))
        _ = down(.right)
        XCTAssertFalse(gesture.recover(pressed: []))
        XCTAssertFalse(gesture.isHoldingBack)
        XCTAssertEqual(down(.left), Output(.swallow))
    }

    func testLostReleaseDoesNotBlockTheNextClick() {
        _ = down(.left)
        _ = down(.right)
        _ = gesture.up(.right)
        XCTAssertEqual(down(.left), Output(.swallow))
        XCTAssertEqual(gesture.up(.left), Output(.pass, deliversPress: true))
    }
}

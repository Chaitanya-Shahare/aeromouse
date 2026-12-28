import AeroMouseCore
import XCTest

final class SwipeGestureTests: XCTestCase {
    private var swipe = SwipeGesture()

    override func setUp() { swipe = SwipeGesture() }

    /// Fingers 60 points apart, moved by `dx` and `dy` from where they landed.
    private func touch(_ fingers: Set<Int>, dx: CGFloat = 0, dy: CGFloat = 0) -> Direction? {
        swipe.update(Dictionary(uniqueKeysWithValues: fingers.map { id in
            (AnyHashable(id), CGPoint(x: 100 + 60 * CGFloat(id) + dx, y: 100 + dy))
        }))
    }

    func testLeftIsNextAndRightIsPrevious() {
        XCTAssertNil(touch([0, 1, 2]))
        XCTAssertNil(touch([0, 1, 2], dx: -30))
        XCTAssertEqual(touch([0, 1, 2], dx: -50), .next)
        XCTAssertNil(touch([]))
        XCTAssertNil(touch([0, 1, 2]))
        XCTAssertEqual(touch([0, 1, 2], dx: 50), .previous)
    }

    func testShortSwipeDoesNothing() {
        _ = touch([0, 1, 2])
        XCTAssertNil(touch([0, 1, 2], dx: -49))
        XCTAssertNil(touch([]))
        _ = touch([0, 1, 2])
        XCTAssertNil(touch([0, 1, 2], dx: -10), "travel must not add up across swipes")
    }

    func testOneSwitchUntilEveryFingerLifts() {
        _ = touch([0, 1, 2])
        XCTAssertEqual(touch([0, 1, 2], dx: -60), .next)
        XCTAssertNil(touch([0, 1, 2], dx: -200))
        XCTAssertNil(touch([0, 1, 2], dx: 200))
        XCTAssertNil(touch([0]))
        XCTAssertNil(touch([0, 1, 2]))
        XCTAssertNil(touch([0, 1, 2], dx: -60), "finger 0 never lifted")
    }

    func testVerticalAndDiagonalSwipesDoNothing() {
        _ = touch([0, 1, 2])
        XCTAssertNil(touch([0, 1, 2], dx: 10, dy: 80))
        XCTAssertNil(touch([0, 1, 2], dx: 200, dy: 80), "already ruled out")
        _ = touch([])
        _ = touch([0, 1, 2])
        XCTAssertNil(touch([0, 1, 2], dx: 60, dy: 40))
    }

    func testOtherFingerCounts() {
        for fingers in [[0], [0, 1], [0, 1, 2, 3], [0, 1, 2, 3, 4]] as [Set<Int>] {
            swipe = SwipeGesture()
            _ = touch(fingers)
            XCTAssertNil(touch(fingers, dx: -100), "\(fingers.count) fingers")
        }
    }

    func testFingersMayLandOneByOne() {
        XCTAssertNil(touch([0]))
        XCTAssertNil(touch([0, 1], dx: -3))
        XCTAssertNil(touch([0, 1, 2], dx: -6))
        XCTAssertEqual(touch([0, 1, 2], dx: -60), .next)
    }

    func testThirdFingerDuringAScroll() {
        _ = touch([0, 1])
        _ = touch([0, 1], dy: 40)
        XCTAssertNil(touch([0, 1, 2], dy: 40))
        XCTAssertNil(touch([0, 1, 2], dx: -80, dy: 40))
    }

    func testFourthFingerMidway() {
        _ = touch([0, 1, 2])
        _ = touch([0, 1, 2], dx: -30)
        XCTAssertNil(touch([0, 1, 2, 3], dx: -40))
        XCTAssertNil(touch([0, 1, 2, 3], dx: -100))
        XCTAssertNil(touch([0, 1, 2], dx: -160))
    }

    func testFingerLiftedMidway() {
        _ = touch([0, 1, 2])
        _ = touch([0, 1, 2], dx: -30)
        XCTAssertNil(touch([0, 1], dx: -80))
        XCTAssertNil(touch([0, 1, 2], dx: -160))
    }

    func testPinchAndRestingFinger() {
        let start: [AnyHashable: CGPoint] = [0: .init(x: 100, y: 100), 1: .init(x: 160, y: 100), 2: .init(x: 220, y: 100)]
        _ = swipe.update(start)
        XCTAssertNil(swipe.update([0: .init(x: 0, y: 100), 1: .init(x: 160, y: 100), 2: .init(x: 320, y: 100)]))
        swipe = SwipeGesture()
        _ = swipe.update(start)
        XCTAssertNil(swipe.update([0: .init(x: 100, y: 100), 1: .init(x: 60, y: 100), 2: .init(x: 120, y: 100)]))
    }

    func testMissedLiftDoesNotBlockTheNextSwipe() {
        _ = touch([0, 1, 2])
        XCTAssertEqual(touch([0, 1, 2], dx: -60), .next)
        XCTAssertNil(touch([5, 6, 7]))
        XCTAssertEqual(touch([5, 6, 7], dx: 60), .previous)
    }
}

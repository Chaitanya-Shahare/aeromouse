import AeroMouseCore
import XCTest

final class ButtonTrackerTests: XCTestCase {
    private let back = 3, forward = 4

    func testForwardIsNextAndBackIsPrevious() {
        var tracker = ButtonTracker()
        XCTAssertEqual(tracker.handle(.down, button: forward) { true }, .swallowAndSwitch(.next))
        XCTAssertEqual(tracker.handle(.down, button: back) { true }, .swallowAndSwitch(.previous))
    }

    func testOtherButtonsPassWithoutLookingUpTheApp() {
        var tracker = ButtonTracker()
        for button in [0, 1, 2, 5] {
            for phase in [ButtonPhase.down, .up] {
                let decision = tracker.handle(phase, button: button) { XCTFail("looked up the app"); return true }
                XCTAssertEqual(decision, .passThrough)
            }
        }
    }

    func testSwallowedDownSwallowsExactlyOneUp() {
        var tracker = ButtonTracker()
        _ = tracker.handle(.down, button: forward) { true }
        // The pointer may be over a pass-through app by now.
        XCTAssertEqual(tracker.handle(.up, button: forward) { false }, .swallow)
        XCTAssertEqual(tracker.handle(.up, button: forward) { true }, .passThrough)
    }

    func testPassedDownPassesItsUp() {
        var tracker = ButtonTracker()
        XCTAssertEqual(tracker.handle(.down, button: back) { false }, .passThrough)
        XCTAssertEqual(tracker.handle(.up, button: back) { true }, .passThrough)
    }

    func testOverlappingButtonsArePairedSeparately() {
        var tracker = ButtonTracker()
        _ = tracker.handle(.down, button: back) { true }
        _ = tracker.handle(.down, button: forward) { false }
        XCTAssertEqual(tracker.handle(.up, button: forward) { true }, .passThrough)
        XCTAssertEqual(tracker.handle(.up, button: back) { true }, .swallow)
    }

    func testLostUpDoesNotAffectTheNextClick() {
        var tracker = ButtonTracker()
        _ = tracker.handle(.down, button: back) { true }
        XCTAssertEqual(tracker.handle(.down, button: back) { false }, .passThrough)
        XCTAssertEqual(tracker.handle(.up, button: back) { false }, .passThrough)
    }
}

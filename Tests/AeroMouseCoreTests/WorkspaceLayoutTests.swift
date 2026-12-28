import AeroMouseCore
import XCTest

final class WorkspaceLayoutTests: XCTestCase {
    /// Workspaces of the two screens interleave, as with force-assigned workspaces.
    private func layout(visible: [String], focused: String) -> WorkspaceLayout {
        let screens = [("1", 2), ("2", 1), ("3", 1), ("5", 2), ("6", 1), ("9", 2)]
        return WorkspaceLayout(listOutput: screens.map { name, screen in
            "\(screen) \(visible.contains(name)) \(name == focused) \(name)"
        }.joined(separator: "\n"))
    }

    func testStaysOnTheScreen() {
        let layout = layout(visible: ["3", "9"], focused: "9")
        XCTAssertEqual(layout.target(.next, onScreen: 1), "6")
        XCTAssertEqual(layout.target(.previous, onScreen: 1), "2")
        XCTAssertEqual(layout.target(.previous, onScreen: 2), "5")
    }

    func testWrapsAroundWithinTheScreen() {
        XCTAssertEqual(layout(visible: ["6", "9"], focused: "6").target(.next, onScreen: 1), "2")
        XCTAssertEqual(layout(visible: ["2", "9"], focused: "2").target(.previous, onScreen: 1), "6")
        XCTAssertEqual(layout(visible: ["3", "9"], focused: "3").target(.next, onScreen: 2), "1")
        XCTAssertEqual(layout(visible: ["3", "1"], focused: "3").target(.previous, onScreen: 2), "9")
    }

    func testSingleWorkspaceAndNamesWithSpaces() {
        let layout = WorkspaceLayout(listOutput: "1 true true web mail\n")
        XCTAssertEqual(layout.target(.next, onScreen: 1), "web mail")
        XCTAssertEqual(layout.target(.previous, onScreen: 1), "web mail")
    }

    func testUnknownScreen() {
        XCTAssertNil(layout(visible: ["3", "9"], focused: "3").target(.next, onScreen: 3))
        XCTAssertNil(WorkspaceLayout(listOutput: "").target(.next, onScreen: 1))
    }

    func testNoCorrectionWhileFocusStays() {
        let before = layout(visible: ["3", "9"], focused: "3")
        XCTAssertNil(before.correction(now: layout(visible: ["2", "9"], focused: "2"), target: "2", onScreen: 1))
    }

    func testFocusJumpToTheOtherScreenIsUndone() {
        let before = layout(visible: ["3", "9"], focused: "3")
        XCTAssertEqual(before.correction(now: layout(visible: ["2", "9"], focused: "9"), target: "2", onScreen: 1), ["2"])
    }

    func testJumpThatReplacedTheOtherScreensWorkspaceIsUndone() {
        let before = layout(visible: ["3", "9"], focused: "3")
        XCTAssertEqual(before.correction(now: layout(visible: ["2", "5"], focused: "5"), target: "2", onScreen: 1), ["9", "2"])
    }
}

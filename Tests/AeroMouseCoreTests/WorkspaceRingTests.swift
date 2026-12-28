import AeroMouseCore
import XCTest

final class WorkspaceRingTests: XCTestCase {
    func testMovesFromTheVisibleWorkspace() {
        let ring = WorkspaceRing(listOutput: "false 2\ntrue 3\nfalse 4\n")
        XCTAssertEqual(ring?.target(.next), "4")
        XCTAssertEqual(ring?.target(.previous), "2")
    }

    func testWrapsAround() {
        XCTAssertEqual(WorkspaceRing(listOutput: "false 2\nfalse 3\ntrue 6")?.target(.next), "2")
        XCTAssertEqual(WorkspaceRing(listOutput: "true 2\nfalse 3\nfalse 6")?.target(.previous), "6")
    }

    func testSingleWorkspaceStaysPut() {
        let ring = WorkspaceRing(listOutput: "true web mail")
        XCTAssertEqual(ring?.target(.next), "web mail")
        XCTAssertEqual(ring?.target(.previous), "web mail")
    }

    func testNoVisibleWorkspace() {
        XCTAssertNil(WorkspaceRing(listOutput: ""))
        XCTAssertNil(WorkspaceRing(listOutput: "false 1"))
    }
}

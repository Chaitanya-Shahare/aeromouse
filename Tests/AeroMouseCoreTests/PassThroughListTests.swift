import AeroMouseCore
import XCTest

final class PassThroughListTests: XCTestCase {
    private let chrome = "com.google.Chrome", ghostty = "com.mitchellh.ghostty"

    func testAppUnderPointerWinsOverFrontmost() {
        let list = PassThroughList()
        XCTAssertFalse(list.shouldSwitch(target: .app(bundleID: chrome), frontmost: ghostty))
        XCTAssertTrue(list.shouldSwitch(target: .app(bundleID: ghostty), frontmost: chrome))
    }

    func testUnknownTargetFallsBackToFrontmost() {
        let list = PassThroughList()
        XCTAssertFalse(list.shouldSwitch(target: .unknown, frontmost: chrome))
        XCTAssertTrue(list.shouldSwitch(target: .unknown, frontmost: ghostty))
        XCTAssertTrue(list.shouldSwitch(target: .unknown, frontmost: nil))
    }

    func testDesktopSwitchesEvenWhenABrowserIsFrontmost() {
        XCTAssertTrue(PassThroughList().shouldSwitch(target: .desktop, frontmost: chrome))
    }

    func testToggleAddsAndRemoves() {
        var list = PassThroughList([chrome])
        list.toggle(ghostty)
        list.toggle(chrome)
        XCTAssertEqual(list.bundleIDs, [ghostty])
    }

    func testWebAppsFollowTheirBrowser() {
        var list = PassThroughList()
        XCTAssertTrue(list.contains("com.google.Chrome.app.abcdef"))
        XCTAssertTrue(list.contains("com.apple.Safari.WebApp.1234"))
        XCTAssertFalse(list.contains("com.example.app.chat"))
        list.toggle("com.google.Chrome.app.abcdef")
        XCTAssertFalse(list.contains(chrome))
    }
}

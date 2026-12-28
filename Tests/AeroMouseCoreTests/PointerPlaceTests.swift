import AeroMouseCore
import XCTest

final class PointerPlaceTests: XCTestCase {
    private let desktop = HitWindow(layer: -2_147_483_603)
    private let window = HitWindow(layer: 0)
    /// A primary monitor, one to its left, one above with a notch-height bar.
    private let menuBars = [
        CGRect(x: 0, y: 0, width: 1920, height: 30),
        CGRect(x: -1920, y: 0, width: 1920, height: 30),
        CGRect(x: 200, y: -982, width: 1512, height: 37),
    ]

    private func place(_ x: CGFloat, _ y: CGFloat, _ hits: [HitWindow], menuBars: [CGRect]? = nil) -> PointerPlace {
        PointerPlace(at: CGPoint(x: x, y: y), hits: hits, menuBars: menuBars ?? self.menuBars)
    }

    func testMenuBarOnEveryMonitor() {
        XCTAssertEqual(place(500, 0, [desktop]), .menuBar)
        XCTAssertEqual(place(500, 29.9, [desktop]), .menuBar)
        XCTAssertEqual(place(500, 30, [window]), .app)
        XCTAssertEqual(place(-1000, 10, [desktop]), .menuBar)
        XCTAssertEqual(place(900, -946, [desktop]), .menuBar)
        XCTAssertEqual(place(900, -945, [window]), .app)
    }

    func testMenuBarItselfAndStatusItems() {
        XCTAssertEqual(place(500, 10, [HitWindow(layer: 24)]), .menuBar)
        XCTAssertEqual(place(1800, 10, [HitWindow(layer: 25), HitWindow(layer: 24)]), .menuBar)
    }

    func testHiddenMenuBar() {
        XCTAssertEqual(place(500, 10, [window], menuBars: []), .app)
        XCTAssertEqual(place(500, 10, [desktop], menuBars: []), .wallpaper)
    }

    func testWallpaperGapsAndDesktopIcons() {
        XCTAssertEqual(place(500, 500, [desktop]), .wallpaper)
        XCTAssertEqual(place(500, 500, [HitWindow(layer: -2_147_483_624)]), .wallpaper)
        XCTAssertEqual(place(500, 500, []), .wallpaper)
    }

    func testAppWindowsIncludingFinder() {
        XCTAssertEqual(place(500, 500, [window, desktop]), .app)
        XCTAssertEqual(place(500, 500, [HitWindow(layer: 3)]), .app)
    }

    func testDockMenusAndPopoversCountAsAnApp() {
        XCTAssertEqual(place(500, 1070, [HitWindow(layer: 20), desktop]), .app)
        XCTAssertEqual(place(500, 100, [HitWindow(layer: 101), desktop]), .app)
        XCTAssertEqual(place(500, 10, [HitWindow(layer: 101), HitWindow(layer: 24)]), .app)
    }

    func testInvisibleWindowsAreIgnored() {
        let invisible = HitWindow(layer: 1000, alpha: 0)
        XCTAssertEqual(place(500, 500, [invisible, desktop]), .wallpaper)
        XCTAssertEqual(place(500, 500, [invisible, window]), .app)
        XCTAssertEqual(place(500, 10, [invisible, desktop]), .menuBar)
    }
}

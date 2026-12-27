import XCTest
@testable import BeakyCore

final class PlacementTests: XCTestCase {
    private let size = CGSize(width: 398, height: 112), beaky: CGFloat = 56
    private func display(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat = 1440, _ h: CGFloat = 900, bar: CGFloat = 30, notch: ClosedRange<CGFloat>? = nil) -> Display {
        Display(frame: CGRect(x: x, y: y, width: w, height: h), area: CGRect(x: x, y: y + 70, width: w, height: h - 70 - bar), notch: notch)
    }
    private func icon(_ x: CGFloat, on d: Display) -> CGRect { CGRect(x: x, y: d.frame.maxY - 30, width: 38, height: 30) }
    private func corner(_ d: Display) -> CGPoint { CGPoint(x: d.area.maxX - 398, y: d.area.maxY - 112) }

    func testTheBubbleIsOnTheDisplayYouTypeIn() {
        let main = display(0, 0), side = display(1440, 0), above = display(0, 900)
        let all = [main, side, above], window = CGRect(x: 1500, y: 200, width: 800, height: 500)
        XCTAssertEqual(Placement.display(typingIn: window, pointer: CGPoint(x: 10, y: 10), of: all), side)
        XCTAssertEqual(Placement.display(typingIn: CGRect(x: 1300, y: 200, width: 800, height: 500), pointer: .zero, of: all), side, "The one with most of it")
        XCTAssertEqual(Placement.display(typingIn: nil, pointer: CGPoint(x: 10, y: 1000), of: all), above, "Without a window, the pointer's")
        XCTAssertEqual(Placement.display(typingIn: CGRect(x: -9_000, y: 0, width: 10, height: 10), pointer: CGPoint(x: 10, y: 1000), of: all), above)
        XCTAssertEqual(Placement.display(typingIn: nil, pointer: CGPoint(x: -5, y: -5), of: all), main)
        XCTAssertNil(Placement.display(typingIn: window, pointer: .zero, of: []))
    }

    func testInFullScreenTheTitleBarIsNotTheWindowInUse() {
        let main = display(0, 0), side = display(1440, 0), above = display(0, 900)
        let bar = CGRect(x: 0, y: 900, width: 1440, height: 32)
        XCTAssertEqual(Placement.inUse([bar, main.frame]), main.frame)
        XCTAssertEqual(Placement.display(typingIn: Placement.inUse([bar, main.frame]), pointer: CGPoint(x: 1500, y: 10), of: [main, side, above]), main)
        let small = CGRect(x: 100, y: 100, width: 300, height: 90), behind = CGRect(x: 0, y: 0, width: 900, height: 600)
        XCTAssertEqual(Placement.inUse([small, behind]), small, "A small window is still the one in use")
        XCTAssertEqual(Placement.inUse([behind, small]), behind)
        XCTAssertNil(Placement.inUse([]))
    }

    func testBeakyHangsUnderItsIcon() {
        let d = display(0, 0), at = Placement.bubble(size, beaky: beaky, icon: icon(1000, on: d), on: d)
        XCTAssertEqual(at.x + size.width - beaky, 1019)
        XCTAssertEqual(at.y + size.height, d.area.maxY)
    }

    func testWithoutAnIconToSeeItIsAtTheTopRight() {
        let d = display(0, 0, notch: 620...820), above = display(0, 900)
        let hidden: [CGRect?] = [
            nil, .zero, CGRect(x: 0, y: -30, width: 38, height: 30),
            icon(700, on: d), icon(800, on: d), // behind the notch
            icon(1000, on: above), // another display, right above this one
            CGRect(x: 1000, y: 900, width: 38, height: 30), // slid up with a menu bar that hides
        ]
        for i in hidden { XCTAssertEqual(Placement.bubble(size, beaky: beaky, icon: i, on: d), corner(d), "\(String(describing: i))") }
        // The menu bar is hidden, but macOS still says that the icon is at the top.
        let full = display(0, 0, bar: 0)
        XCTAssertEqual(Placement.bubble(size, beaky: beaky, icon: icon(1000, on: full), on: full), corner(full))
        XCTAssertNotEqual(Placement.bubble(size, beaky: beaky, icon: icon(830, on: d), on: d), corner(d), "Beside the notch it can be seen")
    }

    /// Every arrangement of two displays, with the icon and the pointer all over them.
    func testNothingIsEverCutOff() {
        let first = display(0, 0, 1512, 982, bar: 38, notch: 660...852)
        for second in [display(1512, 0, 2560, 1440), display(-1024, 200, 1024, 768), display(0, 982, 1080, 1920), display(300, -768, 1024, 768, bar: 0)] {
            let all = [first, second]
            for d in all {
                for step in stride(from: CGFloat(-50), through: d.frame.width + 50, by: 7) {
                    let x = d.frame.minX + step
                    for on in all {
                        let b = CGRect(origin: Placement.bubble(size, beaky: beaky, icon: icon(x, on: d), on: on), size: size)
                        XCTAssertTrue(on.area.contains(b), "\(b) on \(on)")
                        XCTAssertEqual(b.maxY, on.area.maxY)
                    }
                    for y in stride(from: d.frame.minY, to: d.frame.maxY, by: 61) where d.frame.contains(CGPoint(x: x, y: y)) {
                        let n = CGRect(origin: Placement.note(CGSize(width: 360, height: 60), pointer: CGPoint(x: x, y: y), of: all), size: CGSize(width: 360, height: 60))
                        XCTAssertTrue(d.area.contains(n), "\(n) on \(d)")
                    }
                }
            }
        }
    }
}

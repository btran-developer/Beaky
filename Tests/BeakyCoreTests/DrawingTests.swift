import XCTest
@testable import BeakyCore

/// What the list needs each time it is drawn.
final class DrawingTests: XCTestCase {
    func testAnswersAreWorkedOutOnce() {
        var r = Remembered<String, Int>()
        for _ in 0..<3 { XCTAssertEqual(r.answer(to: "abc") { 3 }, 3) }
        XCTAssertEqual(r.answer(to: "ab") { 2 }, 2)
        XCTAssertEqual(r.asked, 2)
        r.clear()
        XCTAssertEqual(r.answer(to: "abc") { 4 }, 4, "Nothing old is left after a change")
    }

    /// Each row asks for its title several times. It used to read the whole copy for that.
    func testTheTitleOfALongCopy() {
        let long = Clip(kind: .text, text: "\n  First line \nsecond" + String(repeating: " and more of it", count: 120_000))
        let picture = Clip(kind: .image, text: String(repeating: "word ", count: 300_000))
        let line = Clip(kind: .code, text: "[" + String(repeating: "{\"id\":1},", count: 200_000))
        let start = Date()
        for _ in 0..<200 { _ = (long.title, picture.title, line.title) }
        XCTAssertLessThan(Date().timeIntervalSince(start), 1)
        XCTAssertEqual(long.title, "First line")
        XCTAssertEqual(picture.title, "Picture: " + Array(repeating: "word", count: 12).joined(separator: " "))
        XCTAssertEqual(line.title.count, 200)
        XCTAssertEqual(Clip(kind: .text, text: " \n ").title, "Blank space")
    }
}

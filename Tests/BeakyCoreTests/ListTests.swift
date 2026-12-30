import XCTest
@testable import BeakyCore

private let utc: Calendar = { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }()
private let noon = utc.date(from: DateComponents(year: 2026, month: 12, day: 26, hour: 12))!

final class GreetingTests: XCTestCase {
    func hello(_ clips: [Clip]) -> String { Greeting(for: clips, now: noon, calendar: utc).words }
    func clips(_ n: Int, _ k: ClipKind = .text, daysAgo: Double = 0) -> [Clip] { (0..<n).map { Clip(kind: k, text: "\(k) \($0)", copiedAt: noon - daysAgo * 86_400) } }

    func testLines() {
        XCTAssertEqual(hello([]), "Nothing yet. Copy something.")
        XCTAssertEqual(hello(clips(3, daysAgo: 1)), "New day. Your copies are here.")
        XCTAssertEqual(hello(clips(1)), "One thing today.")
        XCTAssertEqual(hello(clips(12)), "Twelve things today.")
        XCTAssertEqual(hello(clips(1_234)), "1,234 things today.")
        XCTAssertEqual(hello(clips(1) + clips(1, .secret)), "Two things today. One is a secret.")
        XCTAssertEqual(hello(clips(2, .secret)), "Two things today. Some are secrets.")
        XCTAssertTrue(Greeting(for: clips(1, .secret), now: noon, calendar: utc).guarding)
    }
}

final class PicksTests: XCTestCase {
    let r = (0..<5).map { _ in UUID() }
    func click(_ i: Int, range: Bool = false, _ picks: [Int] = [], current: Int? = 0) -> [Int] {
        Picks.after(clicking: r[i], range: range, in: r, picks: picks.map { r[$0] }, current: current.map { r[$0] }).map { r.firstIndex(of: $0)! }
    }
    func testClicks() {
        XCTAssertEqual(click(2), [0, 2], "the highlighted row counts as the first")
        XCTAssertEqual(click(0), [0])
        XCTAssertEqual(click(4, [0, 2]), [0, 2, 4])
        XCTAssertEqual(click(2, [0, 2, 4]), [0, 4])
        XCTAssertEqual(click(3, range: true), [0, 1, 2, 3])
        XCTAssertEqual(click(1, range: true, [3]), [3, 2, 1], "upwards keeps the order you went")
        XCTAssertEqual(click(4, range: true, [0, 2]), [0, 2, 3, 4])
        XCTAssertEqual(click(2, range: true, current: nil), [2])
    }
}

final class TipTests: XCTestCase {
    func clips(_ texts: [String], apart: Double = 10, kind: ClipKind = .text) -> [Clip] {
        texts.enumerated().map { Clip(kind: kind, text: $1, copiedAt: noon - Double($0) * apart) }
    }
    func testWhenATipIsOffered() {
        let versions = clips(["Payment is due within 30 days of the invoice date.", "Payment is due within 45 days of the invoice date."])
        XCTAssertEqual(Suggest.tip(for: versions), .compare)
        XCTAssertNil(Suggest.tip(for: versions, shown: [.compare]))
        let form = clips(["Maya", "maya@a.example", "Leeds"])
        XCTAssertEqual(Suggest.tip(for: form), .gather)
        XCTAssertNil(Suggest.tip(for: form, shown: [.gather]))
        XCTAssertNil(Suggest.tip(for: clips(["Maya", "maya@a.example", "Leeds"], apart: 30)), "too slow for a form")
        XCTAssertNil(Suggest.tip(for: clips(["a", "b", "c"], kind: .secret)))
        XCTAssertNil(Suggest.tip(for: []))
    }
}

final class TimingTests: XCTestCase {
    func testTidyIsDue() {
        let six = noon + 6 * 3_600
        func due(_ n: Int, _ now: Date, last: Date = .distantPast) -> Bool {
            History(clips: (0..<n).map { Clip(kind: .text, text: "\($0)", copiedAt: noon) }).tidyIsDue(last: last, now: now, calendar: utc)
        }
        XCTAssertTrue(due(5, six))
        XCTAssertFalse(due(4, six))
        XCTAssertFalse(due(5, six - 1))
        XCTAssertFalse(due(5, six + 60, last: six), "once a day")
        let busy = History(clips: (0..<5).map { Clip(kind: .text, text: "\($0)", copiedAt: noon) }), later = 21 * 60 + 30
        XCTAssertFalse(busy.tidyIsDue(last: .distantPast, from: later, now: noon + 9.5 * 3_600 - 1, calendar: utc))
        XCTAssertTrue(busy.tidyIsDue(last: .distantPast, from: later, now: noon + 9.5 * 3_600, calendar: utc))
        XCTAssertTrue(busy.tidyIsDue(last: .distantPast, from: 0, now: noon + 60, calendar: utc), "any time of the day")
    }
    func testSetupSkipsWhatIsAlreadyAllowed() {
        XCTAssertEqual(SetupStep.arriving(at: .paste, canPaste: true), .tryIt)
        XCTAssertEqual(SetupStep.arriving(at: .paste, canPaste: false), .paste)
        XCTAssertEqual(SetupStep.arriving(at: .history, canPaste: true), .history)
        XCTAssertNil(SetupStep.arriving(at: nil, canPaste: true))
    }
}

final class TraySharingTests: XCTestCase {
    func testWhatIsShared() {
        let big = Clip(kind: .image, text: "", imageFile: "big"), small = Clip(kind: .image, text: "", imageFile: "small")
        let tray = Tray(closes: noon, sharing: [Clip(kind: .text, text: "card 4111 1111 1111 1111 for Dana"), big, small]) { Data(count: $0 == "big" ? 5_000_000 : 3) }
        XCTAssertEqual(tray.items[0].text, "card [hidden by Beaky] for Dana")
        XCTAssertFalse(tray.items[0].title.contains("4111"))
        XCTAssertNil(tray.items[1].png)
        XCTAssertEqual(tray.items[2].png?.count, 3)
    }
}

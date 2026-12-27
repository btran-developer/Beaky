import XCTest
@testable import BeakyCore

/// What the screens say about copies, so that it stays true and the useful part comes first.
final class EmptyListTests: XCTestCase {
    private func empty(none: Bool = false, _ f: ClipFilter = .all, query: String = "", opening: Bool = false, paused: Bool = false) -> EmptyList {
        EmptyList(noCopies: none, filter: f, query: query, opening: opening, paused: paused, keys: "Control Command V")
    }

    func testAnEmptyFilterIsNotAFailedSearch() {
        let search = empty(query: "zebra")
        XCTAssertEqual(search.title, "Nothing like that in here")
        let filters = ClipFilter.allCases.map { empty($0) }
        XCTAssertFalse(filters.contains(search))
        XCTAssertEqual(Set(filters.map(\.title)).count, ClipFilter.allCases.count, "Each says what is missing")
        XCTAssertEqual(empty(.pinned, query: "zebra"), search)
        XCTAssertEqual(empty(.pinned, query: "  "), empty(.pinned), "Spaces are not a search")
    }

    func testWithoutCopies() {
        XCTAssertTrue(empty(none: true).words.contains("Control Command V"))
        XCTAssertEqual(empty(none: true, .links), empty(none: true), "Nothing to filter yet")
        XCTAssertTrue(empty(none: true, opening: true, paused: true).words.contains("Always Allow"))
        XCTAssertTrue(empty(none: true, paused: true).words.contains("Resume"), "A copy would not show up while paused")
    }
}

final class CopyWordsTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_798_300_000)
    private func about(_ ago: TimeInterval, _ kind: ClipKind = .text, from: String? = "Mail", pinned: Bool = false) -> String {
        var c = Clip(kind: kind, text: "a", source: from, copiedAt: now - ago)
        c.pinned = pinned
        return c.about(now: now, secretLife: 60)
    }

    func testTheTimeComesBeforeTheApp() {
        XCTAssertEqual(about(5), "Just now, from Mail")
        XCTAssertEqual(about(125), "2 min ago, from Mail")
        XCTAssertEqual(about(7_300, from: nil), "2 hr ago")
        XCTAssertTrue(about(3 * 86_400).hasSuffix(", from Mail"))
        XCTAssertEqual(about(3 * 86_400, pinned: true), "Pinned, from Mail")
        XCTAssertEqual(about(12, .secret), "Gone in 48 s, from Mail")
        XCTAssertEqual(about(99, .secret, from: nil), "Gone in 0 s")
    }

    func testALinkStartsAtItsSite() {
        func title(_ t: String, _ k: ClipKind = .link) -> String { Clip(kind: k, text: t).title }
        XCTAssertEqual(title("https://harbour.example/plan"), "harbour.example/plan")
        XCTAssertEqual(title("HTTPS://harbour.example"), "harbour.example")
        XCTAssertEqual(title("http://harbour.example"), "http://harbour.example", "Not encrypted, which is worth seeing")
        XCTAssertEqual(title("https://a.example is down", .text), "https://a.example is down")
    }
}

final class TidyWordsTests: XCTestCase {
    private func rows(_ keep: Bool...) -> [History.TidyRow] { keep.enumerated().map { .init(clip: Clip(kind: .text, text: "\($0)", copiedAt: Date(timeIntervalSince1970: Double($0))), keep: $1) } }

    func testTheButtonSaysWhatGoes() {
        XCTAssertEqual(rows(true, false, false, false, false).button, "Keep 1 and forget the other 4")
        XCTAssertEqual(rows(true, true, false).button, "Keep 2 and forget the other")
        XCTAssertEqual(rows(false, false).button, "Forget all 2")
        XCTAssertEqual(rows(true, true).button, "Keep all 2")
        XCTAssertEqual([rows(true).button, rows(false).button], ["Keep it", "Forget it"])
        XCTAssertEqual(rows(true, false, false).done, "2 forgotten, 1 pinned.")
        XCTAssertEqual(rows(false).done, "1 forgotten.")
    }

    func testUndoPutsTheDayBack() {
        let r = rows(false, true, false)
        var h = History(clips: r.map(\.clip).reversed())
        let before = h.clips
        h.tidy(r)
        XCTAssertEqual(h.clips.map(\.text), ["1"])
        h.undoTidy(r)
        XCTAssertEqual(h.clips, before)
        h.tidy(r)
        h.add(Clip(kind: .text, text: "new", copiedAt: Date(timeIntervalSince1970: 9)))
        h.undoTidy(r)
        XCTAssertEqual(h.clips.map(\.text), ["new", "2", "1", "0"], "What was copied since then stays")
    }
}

final class ReworkWarningTests: XCTestCase {
    func testItSaysWhatToDo() {
        XCTAssertNil(Grounding.warning(stray: []))
        XCTAssertEqual(Grounding.warning(stray: ["5"]), "Check 5. It is not in your copy.")
        XCTAssertEqual(Grounding.warning(stray: ["5", "2:30"]), "Check 5 and 2:30. They are not in your copy.")
        XCTAssertEqual(Grounding.listed((1...9).map(String.init)), "1, 2, 3, 4, 5, 6 and 3 more")
        XCTAssertEqual(Grounding.listed((1...6).map(String.init)), "1, 2, 3, 4, 5 and 6")
    }
}

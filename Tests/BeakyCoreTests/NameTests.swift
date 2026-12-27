import XCTest
@testable import BeakyCore

/// Names that people give their copies.
final class NameTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_798_300_000)
    private func history(_ texts: String...) -> History {
        History(clips: texts.enumerated().map { Clip(kind: .text, text: $1, source: "Mail", copiedAt: t0 - Double($0)) })
    }

    func testWhatIsTypedBecomesAName() {
        XCTAssertEqual(Clip.name(from: "  Home \n  address "), "Home address")
        XCTAssertNil(Clip.name(from: " \n "))
        XCTAssertEqual(Clip.name(from: String(repeating: "a", count: 90))?.count, Clip.longestName)
        XCTAssertEqual(Clip.name(from: String(repeating: "a", count: 59) + " b")?.count, 59, "No space at the end")
    }

    func testANameKeepsTheCopy() {
        var h = history("a", "b")
        let id = h.clips[1].id
        XCTAssertTrue(h.setName(id, "Reply"))
        XCTAssertTrue(h.clips[1].pinned)
        XCTAssertTrue(h.setName(id, ""))
        XCTAssertNil(h.clips[1].name)
        XCTAssertTrue(h.clips[1].pinned, "Taking the name away must not let the copy be forgotten")
        h.setName(h.clips[0].id, " ")
        XCTAssertFalse(h.clips[0].pinned, "No name, so nothing to keep")
        XCTAssertFalse(h.setName(UUID(), "Gone"))
    }

    func testTheNameStaysWithTheCopy() {
        var h = history("a", "b")
        h.setName(h.clips[1].id, "Reply")
        XCTAssertEqual(h.add(Clip(kind: .text, text: "b", copiedAt: t0 + 1)).name, "Reply", "copied again")
        let named = h.clips[0]
        h.setPinned(named.id, false)
        XCTAssertEqual(h.clips[0].name, "Reply", "unpinned by mistake")
        h.forget([named.id]); h.restore(named)
        XCTAssertEqual(h.clips[0].name, "Reply", "forgotten and brought back")
    }

    func testSecretsHaveNone() {
        var h = history("Summer2024!")
        h.setName(h.clips[0].id, "Door code")
        XCTAssertNil(h.markSecret(h.clips[0].id, now: t0)?.name)
        XCTAssertFalse(h.setName(h.clips[0].id, "Door code"))
        XCTAssertEqual(h.clips[0].heading, "Hidden secret")
        XCTAssertTrue(h.find("door").isEmpty)
    }

    func testANameIsFoundFirst() {
        var h = history("call home", "home by six", "14 Harbour Lane")
        h.setName(h.clips[2].id, "Home address")
        XCTAssertEqual(h.find("HOME").map(\.text), ["14 Harbour Lane", "call home", "home by six"])
        XCTAssertEqual(h.find("home mail six").map(\.text), ["home by six"])
        XCTAssertEqual(h.find("address harbour").map(\.text), ["14 Harbour Lane"], "a word from the name and one from the copy")
        XCTAssertEqual(h.find("").map(\.text), ["call home", "home by six", "14 Harbour Lane"], "The list itself keeps its order")
        XCTAssertEqual(h.find("home", in: .pinned).count, 1)
    }

    func testADescriptionFindsItToo() {
        var h = history("a", "555 0142")
        h.setName(h.clips[1].id, "Dentist")
        XCTAssertEqual(Ask("the number of my dentist", now: t0).best(in: h.clips).first?.text, "555 0142")
    }

    func testTheCopyShowsUnderItsName() {
        var h = history("14 Harbour Lane")
        XCTAssertEqual(h.clips[0].heading, "14 Harbour Lane")
        h.setName(h.clips[0].id, "Home address")
        XCTAssertEqual(h.clips[0].heading, "Home address")
        XCTAssertEqual(h.clips[0].about(now: t0, secretLife: 60), "14 Harbour Lane")
    }

    /// A name is for you. An agent gets the copy you put on the tray, and nothing more.
    func testAnAgentDoesNotGetTheName() throws {
        var h = history("14 Harbour Lane")
        h.setName(h.clips[0].id, "Where Grandma hides the key")
        let sent = String(decoding: try JSONEncoder().encode(Tray(closes: t0, sharing: h.clips)), as: UTF8.self)
        XCTAssertFalse(sent.contains("Grandma"))
    }
}

import XCTest
@testable import BeakyCore

final class UndoTests: XCTestCase {
    private final class Log { var did: [Int] = [] }

    func testTheLatestComesBackFirstAndEachOnlyOnce() {
        var ways = WaysBack(), ids: [UUID] = []
        let log = Log()
        for i in 1...3 { ids.append(ways.add { log.did.append(i) }) }
        ways.take(ids[1])?()
        XCTAssertNil(ways.take(ids[1]), "Its button was clicked, so the key must not do it again")
        XCTAssertFalse(ways.has(ids[1]))
        while let act = ways.takeLast() { act() }
        XCTAssertEqual(log.did, [2, 3, 1])
    }

    func testItHoldsAFewThingsForAFewMinutes() {
        var ways = WaysBack()
        let log = Log(), now = Date()
        for i in 1...WaysBack.most + 2 { ways.add(now: now) { log.did.append(i) } }
        ways.add(now: now + 60) { log.did.append(0) }
        let later = now + WaysBack.lasts
        ways.takeLast(now: later)?()
        XCTAssertNil(ways.takeLast(now: later), "The older ones are let go")
        XCTAssertEqual(log.did, [0])
        for i in 1...WaysBack.most + 2 { ways.add(now: now) { log.did.append(i) } }
        var left = 0
        while ways.takeLast(now: now) != nil { left += 1 }
        XCTAssertEqual(left, WaysBack.most)
    }

    /// What was forgotten must not live on in what would bring it back.
    func testLettingGoFreesWhatItHeld() {
        var ways = WaysBack()
        weak var held: Log?
        do { let log = Log(); held = log; ways.add(now: .distantPast) { log.did.append(1) } }
        XCTAssertNotNil(held)
        ways.drop(Date())
        XCTAssertNil(held)
    }

    func testKeysBelongToTheTextWhileYouType() {
        XCTAssertEqual(KeyRules.commandDelete(search: "harb", held: false), .text)
        XCTAssertEqual(KeyRules.commandDelete(search: "harb", held: true), .text)
        XCTAssertEqual(KeyRules.commandDelete(search: "", held: false), .beaky)
        XCTAssertEqual(KeyRules.commandDelete(search: "", held: true), .nobody, "One press forgets one copy")
        XCTAssertEqual(KeyRules.commandZ(typedLast: true, held: false), .text)
        XCTAssertEqual(KeyRules.commandZ(typedLast: false, held: false), .beaky)
        XCTAssertEqual(KeyRules.commandZ(typedLast: false, held: true), .nobody)
    }

    func testForgettingTheRestSaysHowMuchGoes() {
        var h = History(clips: ["a", "b", "c"].map { Clip(kind: .text, text: $0) })
        XCTAssertTrue(h.forgetQuestion.contains("forgets 3 copies"))
        h.setPinned(h.clips[0].id, true); h.setPinned(h.clips[1].id, true)
        XCTAssertTrue(h.forgetQuestion.contains("forgets 1 copy."), h.forgetQuestion)
        XCTAssertEqual(h.unpinned, 1)
    }
}

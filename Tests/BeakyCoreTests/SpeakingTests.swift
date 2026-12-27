import XCTest
@testable import BeakyCore

final class SpeakingTests: XCTestCase {
    func testAllNewsIsOnUntilSwitchedOff() {
        var s = Silenced(saved: "")
        XCTAssertTrue(News.allCases.allSatisfy { !s[$0] })
        XCTAssertEqual(s.summary, "Everything")
        s[.habit] = true
        XCTAssertEqual(s.summary, "3 of 4")
        XCTAssertEqual(Silenced(saved: s.saved), s)
        for n in News.allCases { s[n] = true }
        XCTAssertEqual(s.summary, "Nothing")
        s[.secret] = false
        XCTAssertFalse(Silenced(saved: s.saved)[.secret])
        XCTAssertEqual(Silenced(saved: "habit,somethingnewer").news, [.habit])
    }

    func testASecretSaysHowToPasteItAndForHowLong() {
        XCTAssertEqual(Message.secretTakenOff("Control Command V").words, "Command V won’t paste it. Press Control Command V within a minute.")
    }

    func testAnAnswerWithASecretSaysHowToPasteIt() {
        XCTAssertFalse(Message.putBack([]).words.contains("secret"))
        XCTAssertTrue(Message.putBack([], secretKeys: "Control Command V").words.hasSuffix("paste it with Control Command V."))
    }

    func testOnlyAnAgentWaits() {
        let agent = Message.handedBack(by: "a", ["b"]), secret = Message.secretTakenOff(""), put = Message.putBack([])
        XCTAssertTrue(agent.waits(for: put) && agent.waits(for: secret))
        XCTAssertFalse(agent.waits(for: agent) || secret.waits(for: put) || put.waits(for: agent))
    }

    func testUnreadThingsFromAnAgentBecomeOneMessage() {
        let one = Message.handedBack(by: "claude-code", ["Fix"]), two = Message.handedBack(by: "claude-code", ["a", "b"])
        XCTAssertEqual(two.after(one).words, "claude-code handed back 3 things. They wait on the agent tray.")
        XCTAssertEqual(one.after(two.after(one)).words, "claude-code handed back 4 things. They wait on the agent tray.")
        XCTAssertTrue(one.after(.handedBack(by: "codex", ["x"])).words.hasPrefix("Your agents handed back 2 things"))
        XCTAssertEqual(one.after(nil), one)
        XCTAssertEqual(one.after(.putBack([])), one)
        XCTAssertEqual(Message.secretTakenOff("").after(one), .secretTakenOff(""))
    }

    func testWhatHasAButtonStaysLonger() {
        XCTAssertGreaterThan(Message.habit(Route(from: "Safari", to: "Notes", kind: .link)).stays, Message.secretTakenOff("").stays)
    }

    func testAHabitIsAskedInFull() {
        let m = Message.habit(Route(from: "Numbers", to: "Mail", kind: .text))
        XCTAssertEqual(m.title, "Always clean these for you?")
        XCTAssertEqual(m.words, "Copies from Numbers that you paste into Mail. You cleaned the last\u{00A0}3.")
    }

    /// The agent writes these, so a long one must not fill the screen.
    func testWhatAnAgentWritesIsKeptShort() {
        let m = Message.handedBack(by: String(repeating: "a", count: 500), ["Fix\n\n" + String(repeating: "b", count: 5_000)])
        XCTAssertLessThan(m.words.count, 150)
        XCTAssertFalse(m.words.contains("\n"))
        XCTAssertEqual(Message.handedBack(by: "claude-code", ["Suggested fix"]).words, "claude-code handed back “Suggested fix”. It waits on the agent tray.")
        XCTAssertEqual(Message.handedBack(by: "claude-code", ["a", "b"]).words, "claude-code handed back 2 things. They wait on the agent tray.")
    }
}

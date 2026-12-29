import XCTest
@testable import BeakyCore

final class NoteLineTests: XCTestCase {
    private let secret = Message.secretTakenOff("keys"), put = Message.putBack([])
    private let habit = Message.habit(Route(from: "Safari", to: "Notes", kind: .link)), agent = Message.handedBack(by: "agent", ["Fix"])

    /// Everything that is shown until the line is empty.
    private func rest(_ line: inout NoteLine) -> [Message?] {
        var out: [Message?] = []
        while let n = line.next() { out.append(n.message); if out.count > 20 { XCTFail("It never ends"); break } }
        return out
    }

    func testCoveredNewsComesBack() {
        var line = NoteLine()
        XCTAssertEqual(line.add(Note(secret))?.message, secret)
        XCTAssertEqual(line.add(Note(put))?.message, put, "The newest is shown at once")
        XCTAssertEqual(line.add(Note("Forgotten."))?.words, "Forgotten.")
        XCTAssertEqual(rest(&line), [put, secret])
        XCTAssertNil(line.up)
    }

    func testAnAgentWaitsAndBecomesOneNote() {
        var line = NoteLine()
        _ = line.add(Note(habit))
        XCTAssertNil(line.add(Note(agent)))
        XCTAssertNil(line.add(Note(agent)))
        XCTAssertEqual(line.up?.message, habit)
        XCTAssertTrue(line.next()?.words.contains("2 things") == true)
        XCTAssertTrue(line.add(Note(agent))?.words.contains("3 things") == true, "Also with the one that is up")
        XCTAssertEqual(rest(&line), [])
    }

    func testNewerNewsOfTheSameKindTakesItsPlace() {
        var line = NoteLine()
        _ = line.add(Note(secret)); _ = line.add(Note(put)); _ = line.add(Note(secret))
        XCTAssertEqual(rest(&line), [put])
    }

    func testAnUndoComesBackAndOtherRepliesDoNot() {
        var line = NoteLine()
        _ = line.add(Note("One forgotten.", button: "Undo") {})
        XCTAssertEqual(line.add(Note(secret))?.message, secret)
        XCTAssertEqual(line.add(Note("Copied."))?.words, "Copied.")
        XCTAssertEqual(line.next()?.message, secret)
        XCTAssertEqual(line.next()?.words, "One forgotten.")
        XCTAssertEqual(line.add(Note("Two forgotten.", button: "Undo") {})?.words, "Two forgotten.")
        XCTAssertEqual(rest(&line), [], "The newer Undo takes its place")
        _ = line.add(Note("Copied.")); _ = line.add(Note("Pasted."))
        XCTAssertEqual(rest(&line), [])
    }

    func testNewsThatIsNoLongerTrueStaysAway() {
        var line = NoteLine(), waits = true
        _ = line.add(Note(secret, still: { waits }))
        _ = line.add(Note(put))
        _ = line.add(Note("Pasted, then wiped from the clipboard."))
        waits = false
        XCTAssertEqual(rest(&line), [put])
    }

    func testAnUndoWaitsForTheWindow() {
        var line = NoteLine()
        _ = line.add(Note("1 copy forgotten.", button: "Undo") {}); _ = line.add(Note("Copied."))
        line.reopened()
        XCTAssertEqual(line.up?.words, "1 copy forgotten.", "Old words go, and the Undo they covered is back")
        line.reopened()
        XCTAssertEqual(line.up?.button, "Undo")
        XCTAssertEqual(line.up?.staysInWindow, Note.undoFor)
        XCTAssertGreaterThan(line.up!.staysInWindow, line.up!.stays, "In the window it is in nobody's way")
    }

    /// One that stays much longer looks as if it never goes.
    func testNothingStaysLongInTheWindow() {
        for note in [Note("Copied."), Note("1 copy forgotten.", button: "Undo") {}] + [secret, put, habit, agent].flatMap({ m in [Note(m), Note(m) {}] }) {
            XCTAssertTrue((5...10).contains(note.staysInWindow), "\(note.words) stays \(note.staysInWindow) seconds")
        }
    }

    func testAMessageShowsWhereYouAre() {
        XCTAssertEqual(MessagePlace.reply(.inUse), .window)
        XCTAssertEqual(MessagePlace.reply(.open), .window)
        XCTAssertEqual(MessagePlace.reply(.closed), .pointer)
        for quiet in [false, true] {
            XCTAssertEqual(MessagePlace.news(.inUse, quiet: quiet), .window)
            for window in [BeakyWindow.open, .closed] { XCTAssertEqual(MessagePlace.news(window, quiet: quiet), quiet ? .pointer : .bubble) }
        }
    }

    func testAButtonNeedsSomethingToDo() {
        XCTAssertNil(Note(put).button)
        XCTAssertEqual(Note(put) {}.button, "Undo")
        XCTAssertEqual(Note(secret).stays, secret.stays, "News is readable in Quiet too")
    }

    /// Any order of any notes: each kind of news that came is shown last with nothing newer of its kind lost, and the line always ends.
    func testNoOrderLosesNews() {
        let all: [Message?] = [secret, put, habit, agent, nil]
        for a in all { for b in all { for c in all { for d in all {
            var line = NoteLine(), shown: Set<News> = []
            let came = [a, b, c, d]
            for m in came { if let n = line.add(m.map { Note($0) } ?? Note("reply")), let k = n.message?.news { shown.insert(k) } }
            for m in rest(&line) { if let k = m?.news { shown.insert(k) } }
            XCTAssertEqual(shown, Set(came.compactMap { $0?.news }))
        } } } }
    }
}

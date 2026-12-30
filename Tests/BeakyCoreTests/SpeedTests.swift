import XCTest
@testable import BeakyCore

/// Every copy goes through these checks while the window waits. A pattern that starts over at each letter is quick on a short text and takes
/// minutes on an awkward one, so each check gets long texts of the kinds that once froze Beaky.
final class SpeedTests: XCTestCase {
    /// Far more than any of them needs on a slow machine, and far less than they took.
    static let most = 2.0

    private func quick(_ name: String, _ text: String, _ work: (String) -> Void) {
        let start = Date()
        work(text)
        let took = Date().timeIntervalSince(start)
        XCTAssertLessThan(took, Self.most, "\(name) took \(took) seconds for \(text.utf8.count) bytes")
    }

    private func many(_ n: Int, _ line: (Int) -> String) -> String { (0..<n).map(line).joined() }

    private var awkward: [(String, String)] {
        [("empty rows of a spreadsheet", "Name" + many(18_000) { _ in "\n" } + "Total"),
         ("rows with only spaces", "Name" + many(6_000) { _ in " \t\n" } + "Total"),
         ("a long gap", "a" + many(60_000) { _ in " " } + "b"),
         ("JSON on one line", "[" + many(2_000) { "{\"id\":\($0),\"type\":\"node\",\"hash\":\"a81f\"}," } + "0]"),
         ("many downloads on one line", many(9_000) { _ in "curl a && " }),
         ("many shells on one line", many(19_000) { _ in "sh a " }),
         ("many pipes", "curl a" + many(45_000) { _ in "|b" }),
         ("many flags", "rm " + many(30_000) { _ in "-r " } + "x"),
         ("one long flag", "rm -" + many(90_000) { _ in "r" } + "/ xattr -" + many(9_000) { _ in "c" }),
         ("dots", many(9_000) { _ in "a." }),
         ("words with dashes", many(4_900) { _ in "eyJ-" }),
         ("contacts", many(2_000) { "Person \($0), user\($0)@example.com\n" }),
         ("links", many(3_000) { "https://example.com/\($0)?utm_source=x&id=\($0)\n" }),
         ("a paragraph cut into lines", many(9_000) { "the quick brown fox jumps over line \($0)\n" })]
    }

    func testCopying() { for (name, text) in awkward { quick(name, text) { var i = Intake(); _ = i.read($0, inputCount: 1) } } }
    func testAsLongAsBeakyKeeps() {
        for (name, unit) in [("log", "2026-12-30 09:14:02 INFO request 81 served from cache\n"), ("one word", "passwordsecret"), ("links", "http://a.example:80/x "),
                             ("keys that never end", "-----BEGIN PRIVATE KEY-----\n"), ("dashes", "eyJ-sk-")] {
            quick(name, String(repeating: unit, count: 1_900_000 / unit.utf8.count)) { var i = Intake(); _ = i.read($0, inputCount: 1) }
        }
    }
    func testWarning() { for (name, text) in awkward { quick(name, text) { _ = PasteGuard.check($0) } } }
    func testCleaning() { for (name, text) in awkward { quick(name, text) { _ = CleanPaste.clean($0) } } }

    func testForAI() {
        for (name, text) in awkward { quick(name, text) { _ = StandInTable.hide(in: $0) } }
        quick("a long word with dashes", many(20_000) { _ in "eyJ-" }) { _ = StandInTable.hide(in: $0) }
        let names = (0..<2_000).map { "Name\($0) Last\($0)" }, list = names.joined(separator: "\n")
        quick("names", list) { text in
            let (ai, table) = StandInTable.hide(in: text, names: names)
            XCTAssertEqual(table.swaps.count, names.count)
            XCTAssertEqual(table.restore(ai), text)
        }
    }

    func testSignInTokensAreStillFound() {
        let token = "eyJ" + "hbGciOiJI" + ".eyJ" + "zdWIiOiIx" + ".c2lnbmF0dXJl"
        for text in [token, "Bearer \(token)", "token=\(token)", "my-\(token)", "eyJ-\(token)"] {
            XCTAssertEqual(SecretDetector.label(for: text), "sign-in token", text)
            let (ai, table) = StandInTable.hide(in: text)
            XCTAssertFalse(ai.contains("eyJ"), ai)
            XCTAssertEqual(table.restore(ai), text)
        }
        XCTAssertNotEqual(SecretDetector.label(for: "eyJhbGciOiJI and eyJzdWIiOiIx.c2lnbmF0dXJl"), "sign-in token")
    }

    func testComparing() {
        func lines(_ n: Int, _ word: String) -> [String] { (0..<n).map { "\(word) \($0)" } }
        quick("nothing in common", lines(14_000, "a").joined(separator: "\n")) { _ = Comparison($0, lines(14_000, "b").joined(separator: "\n")) }
        let list = lines(9_000, "row")
        // In another order, but the same on each run.
        let mixed = list.indices.map { list[$0 * 7_919 % list.count] }
        quick("the same lines in another order", list.joined(separator: "\n")) { XCTAssertGreaterThan(Comparison($0, mixed.joined(separator: "\n")).changeCount, 10) }
        quick("the same few lines", (0..<9_000).map { "\($0 % 3)" }.joined(separator: "\n")) { _ = Comparison($0, (0..<9_000).map { "\($0 % 5 % 3)" }.joined(separator: "\n")) }
        quick("dots", many(20_000) { _ in "." }) { _ = Comparison($0, "x" + $0) }
    }

    func testALongTextWithFewChanges() {
        let old = (0..<20_000).map { $0 % 4 == 0 ? "}" : "line \($0)" }
        var new = old
        new[41] = "line x"; new.remove(at: 9_000 + 1); new.insert("added", at: 15_000)
        let c = Comparison(old.joined(separator: "\n"), new.joined(separator: "\n"))
        XCTAssertEqual(c.summary, ["line 41 → line x", "Removed: line 9001", "Added: added"])
        XCTAssertEqual(c.first.map(\.text).joined(), old.joined(separator: "\n"))
        XCTAssertEqual(c.second.map(\.text).joined(), new.joined(separator: "\n"))
    }
}

import XCTest
@testable import BeakyCore

final class CapitalsTests: XCTestCase {
    private func check(_ how: Capitals, _ from: String, _ to: String, _ why: String = "", line: UInt = #line) {
        XCTAssertEqual(how.apply(to: from), to, why, line: line)
    }

    func testUpperAndLower() {
        check(.upper, "It's 5 o’clock, café", "IT'S 5 O’CLOCK, CAFÉ")
        check(.lower, "HELLO There\n\tNASA", "hello there\n\tnasa")
        check(.lower, "", "")
    }

    func testAddressesStay() {
        let link = "https://harbour.example/Plan?Id=aB3", mail = "Dana.O@harbour.example"
        for how in Capitals.allCases {
            let out = how.apply(to: "see \(link) or write \(mail) now")
            XCTAssertTrue(out.contains(link) && out.contains(mail), out)
        }
    }

    func testSentences() {
        check(.sentence, "THE BOAT LEAVES AT NINE. BRING A COAT! I THINK I’LL COME", "The boat leaves at nine. Bring a coat! I think I’ll come")
        check(.sentence, "Ask About The NASA Report On Your iPhone, And The PDFs", "Ask about the NASA report on your iPhone, and the PDFs", "Names keep their capitals")
        check(.sentence, "hELLO tHERE", "Hello there", "Caps Lock was on")
        check(.sentence, "bring food, e.g. bread. version 3.5 is out", "Bring food, e.g. bread. Version 3.5 is out")
        check(.sentence, "- milk\n- eggs\n\nthanks", "- Milk\n- Eggs\n\nThanks")
        check(.sentence, "this line was cut by the width of a page and\ngoes on here", "This line was cut by the width of a page and\ngoes on here")
    }

    func testTitles() {
        check(.title, "a guide to the harbour of leeds", "A Guide to the Harbour of Leeds")
        check(.title, "what are you waiting for", "What Are You Waiting For", "The last word counts")
        check(.title, "don't miss the follow-up", "Don't Miss the Follow-Up")
    }

    /// Changing capitals must not lose or move anything else.
    func testNothingElseChanges() {
        let text = "  Dear 👩‍👩‍👧‍👦,\r\n\tthe Straße is — “closed”…  \u{00A0}Ünal's §4(b) "
        for how in [Capitals.sentence, .title, .lower] { XCTAssertEqual(how.apply(to: text).lowercased(), text.lowercased()) }
    }
}

final class TidyJSONTests: XCTestCase {
    private func fault(_ text: String) -> TidyJSON.Fault? {
        if case .failure(let f) = TidyJSON.tidy(text) { return f }
        return nil
    }

    func testOneThingOnEachLine() throws {
        let tidy = try TidyJSON.tidy(#" {"b":1.0,"a":[true,null,{}],"empty":[ ],"c":"x, {y}: \"z\" \u00e9"}"# + "\n").get()
        XCTAssertEqual(tidy, """
        {
          "b": 1.0,
          "a": [
            true,
            null,
            {}
          ],
          "empty": [],
          "c": "x, {y}: \\"z\\" \\u00e9"
        }
        """)
        XCTAssertEqual(try TidyJSON.tidy(tidy).get(), tidy, "Tidy stays tidy")
    }

    /// An order number of 20 digits, a name used twice, or an exponent would come back different from most JSON tools.
    func testNothingIsRewritten() throws {
        let text = #"{"id":12345678901234567890,"z":1,"a":-0.10,"z":2E+05,"s":"é 👩‍👧 \/"}"#
        let tidy = try TidyJSON.tidy(text).get()
        XCTAssertEqual(tidy.replacingOccurrences(of: "\n  ", with: "").replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\": ", with: "\":"), text)
        XCTAssertEqual(try TidyJSON.tidy("[\u{00A0}1,\u{200B}\r\n2]").get(), "[\n  1,\n  2\n]", "What a web page leaves behind")
    }

    func testItSaysWhatIsWrongAndWhere() {
        func check(_ text: String, _ words: String, line: Int = 1, at: Int, _ l: UInt = #line) {
            XCTAssertEqual(fault(text), TidyJSON.Fault(line: line, at: at, words: words), line: l)
        }
        check("{\n  \"a\": 1\n  \"b\": 2\n}", "A comma or } is missing here", line: 3, at: 13)
        check("[1,\r\n2,]", "This comma is one too many", line: 2, at: 6)
        check("{\"a\" 1}", "A colon is missing here", at: 5)
        check("{a: 1}", "A name in double quotes should be here", at: 1)
        check("{“a”: 1}", "JSON needs straight double quotes here", at: 1)
        check("['a']", "JSON needs straight double quotes here", at: 1)
        check("[\"a]", "The closing quote is missing", at: 1)
        check("[\"C:\\Users\"]", "This backslash needs another one before it", at: 4)
        check("[\"\\u12\"]", "Four digits should follow this", at: 2)
        check("[01]", "This is not a number JSON knows", at: 1)
        check("[1.]", "This is not a number JSON knows", at: 1)
        check("[yes]", "A value should be here", at: 1)
        check("{\"a\": 1", "The end is missing", at: 7)
        check("{\"a\":", "The end is missing", at: 5)
        check("{} {}", "Something comes after the end", at: 3)
        check(String(repeating: "[", count: 5_000), "Too many things inside each other", at: TidyJSON.deepest + 1)
    }

    func testWhenItIsOffered() {
        XCTAssertTrue(TidyJSON.fits("\n {\"a\": 1}") && TidyJSON.fits("[1]"))
        XCTAssertFalse(TidyJSON.fits("Dear Dana") || TidyJSON.fits("") || TidyJSON.fits("\"a\""))
    }
}

final class DraftTests: XCTestCase {
    private let t0 = Date(timeIntervalSince1970: 1_798_300_000)
    private func history(_ texts: String...) -> History {
        History(clips: texts.enumerated().map { Clip(kind: .text, text: $1, rtf: Data([1]), source: "Mail", copiedAt: t0 - Double($0)) })
    }

    func testSavingChangesTheCopyInPlace() throws {
        var h = history("newest", "teh boat", "oldest")
        h.setName(h.clips[1].id, "Boat")
        let before = h.clips
        let old = try XCTUnwrap(h.fix(Draft(before[1], text: "https://harbour.example")))
        XCTAssertEqual(h.clips.map(\.text), ["newest", "https://harbour.example", "oldest"])
        XCTAssertEqual(h.clips[1].id, before[1].id)
        XCTAssertEqual(h.clips[1].name, "Boat")
        XCTAssertTrue(h.clips[1].pinned)
        XCTAssertEqual(h.clips[1].kind, .link, "It is what it is now")
        XCTAssertNil(h.clips[1].rtf, "The styled text still has the old words")
        XCTAssertTrue(h.unfix(old))
        XCTAssertEqual(h.clips, before)
    }

    func testTwoCopiesNeverHaveTheSameWords() throws {
        var h = history("teh boat", "x", "the boat")
        h.setName(h.clips[2].id, "Boat")
        let before = h.clips
        let old = try XCTUnwrap(h.fix(Draft(before[0], text: "the boat")))
        XCTAssertEqual(h.clips.map(\.text), ["the boat", "x"])
        XCTAssertEqual(h.clips[0].name, "Boat", "The name you gave the other one must not get lost")
        XCTAssertTrue(h.clips[0].pinned)
        XCTAssertTrue(h.unfix(old))
        XCTAssertEqual(h.clips, before)
    }

    func testASecretIsNeverSavedOrShown() {
        let key = "ghp_" + String(repeating: "aB3", count: 12)
        var h = history("the key")
        let draft = Draft(h.clips[0], text: key)
        XCTAssertNil(h.fix(draft))
        XCTAssertEqual(h.clips[0].text, "the key")
        XCTAssertEqual(draft.asCopy(at: t0).kind, .secret)
        XCTAssertEqual(Draft.refusal(for: draft.asCopy()), .secret)
        _ = h.markSecret(h.clips[0].id, now: t0)
        XCTAssertNil(h.fix(Draft(history("a").clips[0], text: "b")), "gone")
        XCTAssertNil(h.fix(Draft(h.clips[0], text: "b")), "a secret by now")
        XCTAssertFalse(h.unfix([h.clips[0]]))
    }

    func testWordsYouCalledASecretStayOne() {
        var h = history("Summer2024!", "Sumer2024!")
        _ = h.markSecret(h.clips[0].id, now: t0)
        XCTAssertNil(h.fix(Draft(h.clips[1], text: "Summer2024!")))
    }

    func testNotASecretHoldsForTheFixedCopy() {
        let key = "ghp_" + String(repeating: "aB3", count: 12)
        var c = Clip(kind: .text, text: key + "x", copiedAt: t0)
        c.notSecret = true
        let fixed = Draft(c, text: key).asCopy(at: t0)
        XCTAssertEqual(fixed.kind, .text)
        XCTAssertEqual(fixed.notSecret, true)
    }

    func testWhatCanBeFixed() {
        XCTAssertNil(Draft.refusal(for: Clip(kind: .code, text: "a")))
        XCTAssertEqual(Draft.refusal(for: Clip(kind: .image, text: "a")), .picture)
        XCTAssertEqual(Draft.refusal(for: Clip(kind: .text, text: String(repeating: "a", count: Draft.longest + 1))), .tooLong)
        XCTAssertFalse(Draft(Clip(kind: .text, text: "a")).changed)
        XCTAssertTrue(Draft(Clip(kind: .text, text: "a"), text: " \n").isEmpty)
    }
}

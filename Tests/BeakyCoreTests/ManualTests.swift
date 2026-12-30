import XCTest
@testable import BeakyCore

/// Keeps the manual in step with the app. The app only compiles on a Mac, so these read its source, which works everywhere.
///
/// When one fails after you added something, write it into `Sources/BeakyCore/Manual.swift`. That is the point of the test.
final class ManualTests: XCTestCase {
    /// Buttons that people understand from the screen they are on, so the manual would only get longer. Everything else on a
    /// screen has to be in the manual. Add a name here only when its own screen says all there is to say.
    private static let explainedOnScreen: Set<String> = [
        // Setup, which walks through itself.
        "Quit Beaky", "Open Applications", "Go on without saving", "Keep my history", "Reopen Beaky", "Open System Settings",
        "Allow pasting", "Start using Beaky", "Paste a test", "Finish anyway", "Skip, I will press Command V myself", "Try it",
        // Answers to a question or a warning that is on screen.
        "Yes", "No", "Not now", "Cancel", "Don’t paste, forget it", "Keep the new one", "Yes, forget them", "Pick them",
        // The one thing a screen is for, or a small choice on it.
        "Paste next", "Paste it clean", "Paste this", "Paste as a list", "Paste as a table row", "Paste the changes", "Paste and forget", "Copy for 10 s",
        "Copy the original", "Swap sides", "Leave it all as it is", "Forget", "Forget it", "Remove", "Open", "Open the tray for an hour", "One more hour", "Throw it away",
        // The manual itself, and the way back.
        "More", "Manual", "How this works", "How privacy works", "Copy this", "Copied", "Back",
        // The usual editing keys inside a text field.
        "Redo", "Cut", "Copy", "Select All",
    ]

    /// Buttons whose name is not written where they are drawn, and where it comes from.
    private static let namedElsewhere: Set<String> = [
        "f.rawValue", // ClipFilter, checked below
        "how.rawValue", // Reshape, checked below
        "way.rawValue", // Capitals, checked below
        "p.rawValue", // the manual's own pages
        "button", // Undo or Yes, on a note beside the pointer or in the speech bubble
        "n.name", // News, checked below
        "s.silenced.summary", // how much of the news is on
        "a.name", // the name of an open app
        "s.tidyRows.button", // TidyWordsTests
        "r.clip.heading", // a copy in Tidy today
    ]

    /// Names that belong to macOS.
    private static let fromMacOS: Set<String> = ["Options", "Clipboard"]

    /// The words in the manual for each key that Beaky listens to.
    private static let keys = [
        "kVK_Escape": "Escape", "kVK_UpArrow": "the arrow keys", "kVK_DownArrow": "the arrow keys", "kVK_Return": "Shift Return",
        "kVK_ANSI_P": "Command P", "kVK_ANSI_R": "Command R", "kVK_ANSI_E": "Command E", "kVK_Delete": "Command Delete", "kVK_ANSI_N": "Control Command N",
    ]

    private let app = InterfaceRulesTests.folder

    // MARK: The app has it, so the manual must too

    func testEveryButtonAndSettingIsInTheManual() throws {
        let named = Self.namesInManual
        var found: Set<String> = []
        for (file, text) in try sources() {
            for control in Controls.all(in: text) {
                XCTAssertFalse(control.names.isEmpty && !Self.namedElsewhere.contains(control.code),
                               "\(file) has a control without a name this test can read: \(control.code). Say in namedElsewhere where the name comes from.")
                found.formUnion(control.names)
            }
        }
        for name in found.subtracting(named).subtracting(Self.explainedOnScreen).sorted() {
            XCTFail("“\(name)” is on a screen, but not in the manual. Write **\(name)** on the page it belongs to.")
        }
        XCTAssertGreaterThan(found.count, 60, "The search for buttons no longer finds them")
        XCTAssertEqual(Self.explainedOnScreen.subtracting(found).sorted(), [], "No longer on any screen, so take it off the list")
        XCTAssertEqual(Self.explainedOnScreen.intersection(named).sorted(), [], "In the manual after all, so take it off the list")
    }

    func testEveryFilterAndReworkIsInTheManual() throws {
        for f in ClipFilter.allCases { XCTAssertTrue(Self.namesInManual.contains(f.rawValue), f.rawValue) }
        for c in Capitals.allCases { XCTAssertTrue(Self.names(on: .edit).contains(c.rawValue), c.rawValue) }
        let cases = try XCTUnwrap(source("Reshape.swift").components(separatedBy: "\n").first { $0.contains("case ") && $0.contains("\"") })
        let names = Controls.literals(in: cases)
        XCTAssertFalse(names.isEmpty)
        for n in names { XCTAssertTrue(Self.namesInManual.contains(n), n) }
    }

    func testAllNewsIsInTheManual() {
        for n in News.allCases { XCTAssertTrue(Self.names(on: .settings).contains(n.name), n.name) }
    }

    func testEveryKeyIsInTheManual() throws {
        let code = try source("App.swift") + source("AppState+Keys.swift"), manual = Self.plain
        // Letters are found by what is on the key, since its place depends on the keyboard.
        for r in Pattern(#"p\.letter == "[\w,]""#).ranges(in: code) {
            let letter = code[r].dropLast().suffix(1).uppercased()
            let words = letter == "," ? "Command with the comma key" : "Command \(letter) "
            XCTAssertTrue(manual.contains(words), "The manual never says “\(words)”")
        }
        for key in Set(Pattern(#"kVK_\w+"#).ranges(in: code).map { String(code[$0]) }).sorted() {
            guard let words = Self.keys[key] else { XCTFail("Beaky listens to \(key). Put it on the Keyboard page, and its words in this test."); continue }
            XCTAssertTrue(manual.contains(words), "\(key): the manual never says “\(words)”")
        }
        XCTAssertTrue(code.contains("(1...9).contains(n)") && manual.contains("Command 1 to Command 9"))
    }

    /// The question mark is how people get from a screen to its page.
    func testEveryScreenOpensItsPage() throws {
        let setup: Set<String> = ["Set up Beaky", "Put Beaky in Applications"]
        var screens = 0
        for (file, text) in try sources() where file != "Style.swift" {
            for head in Controls.calls("Head(title:", in: text) {
                screens += 1
                XCTAssertTrue(head.contains("help: .") || !setup.isDisjoint(with: Controls.literals(in: head)), "\(file): no page for \(head)")
            }
        }
        XCTAssertGreaterThan(screens, 9)
    }

    /// Each flow walks through something Beaky does, also the things without a button. So it names the words that tell people.
    func testEveryFlowIsInTheManual() throws {
        let line = Pattern(#"^ +\("[^"]+", (nil|\.\w+), "[^"]+", \w+\),$"#, [.anchorsMatchLines])
        let code = try source("Flows.swift"), rows = line.ranges(in: code).map { String(code[$0]) }
        let all = try sources().filter { $0.0.hasPrefix("Flows") }.map(\.1).joined()
        let flows = Pattern(#"static func \w+\(\) \{"#).ranges(in: all).count
        XCTAssertEqual(rows.count, flows, "Each flow needs a line with its page and words from that page")
        for row in rows {
            let parts = Controls.literals(in: row)
            guard let name = Pattern(#"\.\w+"#).first(in: String(row.split(separator: ",")[1])) else { continue }
            guard let page = ManualPage.allCases.first(where: { ".\($0)" == name }) else { XCTFail("No page \(name)"); continue }
            XCTAssertTrue(Self.plain(page).contains(parts[1]), "The \(parts[0]) flow says the page “\(page.rawValue)” has the words “\(parts[1])”")
        }
    }

    // MARK: The manual says it, so the app must have it

    func testEveryNameInTheManualIsInTheApp() throws {
        var known = Self.fromMacOS.union(ClipFilter.allCases.map(\.rawValue)).union(Capitals.allCases.map(\.rawValue)).union(News.allCases.map(\.name))
        for (_, text) in try sources() { known.formUnion(Controls.literals(in: text).map(Controls.shown)) }
        for page in ManualPage.allCases {
            for name in Self.names(on: page) where !known.contains(name) {
                XCTFail("The page “\(page.rawValue)” mentions “\(name)”, which is on no screen")
            }
        }
    }

    /// An example has to do what the page says it does.
    func testEveryExampleWorks() throws {
        for page in ManualPage.allCases {
            guard let text = page.example?.text else { continue }
            XCTAssertNil(SecretDetector.label(for: text), "\(page) would be hidden")
            XCTAssertNil(PasteGuard.check(text), "\(page) would warn")
            switch page {
            case .find: XCTAssertEqual(History(clips: [Clip(kind: .text, text: text)]).find("plumber").count, 1)
            case .clean: XCTAssertEqual(CleanPaste.clean(text).text, "https://harbour.example/plan")
            case .edit:
                XCTAssertTrue(TidyJSON.fits(text))
                XCTAssertNotEqual(try TidyJSON.tidy(text).get(), text)
            case .forAI: XCTAssertFalse(StandInTable.hide(in: text).table.swaps.isEmpty)
            case .tray: XCTAssertEqual(Tray.safe(text), text)
            case .nest:
                var h = History(clips: [Clip(kind: .text, text: "home by six"), Clip(kind: .text, text: text)])
                h.setName(h.clips[1].id, "Home address")
                XCTAssertEqual(h.find("home").first?.text, text)
            case .compare: XCTAssertEqual(Comparison(text, text.replacingOccurrences(of: "45", with: "30")).changeCount, 1)
            case .rework: XCTAssertEqual(Grounding.leftOut(of: "5 January", from: text, timesOnly: true).isEmpty, false, "It has more than one date to list")
            default: XCTFail("Try the new example on “\(page.rawValue)” here")
            }
        }
    }

    /// The numbers come from the rules. This one is part of a name, so it is compared instead.
    func testTheEveningIsTheOneInTheRules() throws {
        let hour = try XCTUnwrap(Pattern(#"hour, from: now\) >= (\d+)"#).first(in: sourceOfRules("History.swift"), group: 1).flatMap { Int($0) })
        XCTAssertTrue(Self.plain(.nest).contains("from \(hour - 12) PM"))
        XCTAssertTrue(try source("Screens.swift").contains("From \(hour - 12) PM"))
    }

    /// On a page of facts there is nothing to count, so each has a few words to find it by.
    func testFactsHaveALead() {
        for page in [ManualPage.guards, .settings] {
            for fact in page.steps("keys") {
                let lead = fact.components(separatedBy: "\n")
                XCTAssertEqual(lead.count, 2, fact)
                XCTAssertTrue(lead[0].count < 30 && !lead[0].contains("**"), lead[0])
            }
        }
        for page in ManualPage.allCases where page.inOrder { XCTAssertFalse(page.steps("keys").contains { $0.contains("\n") }, page.rawValue) }
    }

    func testLengthsOfTime() {
        XCTAssertEqual([10, 60, 600, 3_600, 7_200, 5_400].map { span($0) }, ["10 seconds", "a minute", "10 minutes", "an hour", "2 hours", "90 minutes"])
    }

    /// ⌃ was read as Shift, so the manual spells keys out.
    func testKeysAreSpelledOut() {
        XCTAssertNil(Self.plain.first { "⌃⌘⇧⌥↩⌫".contains($0) })
    }

    // MARK: The same words for an agent

    func testAnAgentGetsAllOfIt() {
        let text = ManualText.all
        for page in ManualPage.allCases {
            XCTAssertTrue(text.contains("\n## \(page.rawValue)\n\n\(page.what)\n"), page.rawValue)
            // A lead and the rest of its fact are on two lines in Beaky, and on one here.
            for step in page.steps(ManualText.keys).flatMap({ $0.components(separatedBy: "\n") }) { XCTAssertTrue(text.contains(step), step) }
            if let example = page.example { XCTAssertTrue(text.contains(example.text) && text.contains(example.then), page.rawValue) }
        }
        XCTAssertTrue(text.contains("\n1. Copy something as usual"), "Steps have numbers")
        XCTAssertTrue(text.contains("\n- Risky command: Something in"), "Facts don’t")
    }

    /// Claude Code cuts what a command prints after 30,000 characters, and then the last pages would be missing without a word.
    func testAnAgentCanTakeItInOneGo() { XCTAssertLessThan(ManualText.all.count, 28_000) }

    /// The manual for an agent names a shortcut, since the command can't see which one the person chose.
    func testTheShortcutForAnAgentIsTheUsualOne() throws {
        XCTAssertTrue(try source("HotKey.swift").contains("case .controlCommandV: \"\(ManualText.keys)\""))
    }

    // MARK: Reading both

    private static func marked(_ p: ManualPage) -> String { ([p.what] + p.steps("Control Command V")).joined(separator: "\n") }
    private static func plain(_ p: ManualPage) -> String { marked(p).replacingOccurrences(of: "**", with: "") }
    private static var plain: String { ManualPage.allCases.map { plain($0) }.joined(separator: "\n") }
    private static func names(on p: ManualPage) -> [String] {
        // Between the first and second pair of stars, the third and fourth, and so on.
        marked(p).components(separatedBy: "**").enumerated().filter { $0.offset % 2 == 1 }.map(\.element)
    }
    private static var namesInManual: Set<String> { Set(ManualPage.allCases.flatMap { names(on: $0) }) }

    private func source(_ name: String) throws -> String { try String(contentsOf: app.appendingPathComponent(name), encoding: .utf8) }
    private func sourceOfRules(_ name: String) throws -> String { try source("../BeakyCore/\(name)") }
    private func sources() throws -> [(String, String)] {
        try FileManager.default.contentsOfDirectory(atPath: app.path).filter { $0.hasSuffix(".swift") }.sorted().map { ($0, try source($0)) }
    }
}

/// Finds what a person can click, by reading Swift source.
private enum Controls {
    struct Control { let code: String, names: [String] }

    static func all(in text: String) -> [Control] {
        var out: [Control] = []
        for start in ["Button(", "Menu(", "Toggle(", "Picker(", "Link(", "row(", "keyed(", "connection(", "addItem(withTitle:"] {
            for call in calls(start, in: text) {
                // The rest of the call says what it does, not what it is called.
                let name = firstArgument(call)
                if name.hasPrefix("$0") || name.hasPrefix("_ ") || name.hasPrefix("action:") { continue } // named by its row, or by its label below
                let names = literals(in: name).map(shown).filter { !$0.isEmpty }
                out.append(Control(code: name, names: names + (name.contains("pasteWord") && names.isEmpty ? ["Paste"] : [])))
            }
        }
        // Button { … } label: { … }
        for r in ranges(of: "label: {", in: text) {
            let block = balanced(text, from: text.index(before: r.upperBound))
            for call in calls("Text(", in: block) {
                let name = firstArgument(call)
                if name.hasPrefix("r.clip.pasteCount") || name.hasPrefix("r.keep") { continue } // what is known about a copy
                out.append(Control(code: name, names: literals(in: name).map(shown).filter { !$0.isEmpty }))
            }
        }
        // A button that is only a picture has its name in its description.
        for call in calls(".accessibilityLabel(", in: text) where call.hasPrefix("\"") {
            let after = literals(in: call).map(shown)
            if text.contains(".help(\(call)).accessibilityLabel(\(call))") { out.append(Control(code: call, names: after)) }
        }
        return out
    }

    /// A name as people see it: Beaky's paste buttons say Paste, and a name ends where something is filled in.
    static func shown(_ literal: String) -> String {
        let t = literal.replacingOccurrences(of: "\\(s.pasteWord)", with: "Paste")
        return (t.components(separatedBy: "\\(").first ?? t).trimmingCharacters(in: .whitespaces)
    }

    /// What is between the brackets of each call. A longer name that ends the same, such as BigButton, does not count.
    static func calls(_ start: String, in text: String) -> [String] {
        ranges(of: start, in: text).filter { r in
            r.lowerBound == text.startIndex || start.hasPrefix(".") || !(text[text.index(before: r.lowerBound)].isLetter)
        }.map { r in
            let open = text[r].firstIndex(of: "(")!
            return String(balanced(text, from: open).dropFirst(text.distance(from: open, to: r.upperBound) - 1)).trimmingCharacters(in: .whitespaces)
        }
    }

    /// The words between quotes, with `\(…)` left as it is.
    static func literals(in code: String) -> [String] {
        var out: [String] = [], i = code.startIndex
        while i < code.endIndex {
            if code[i] == "\"" { let end = endOfString(code, from: i); out.append(String(code[code.index(after: i)..<end])); i = end }
            if i < code.endIndex { i = code.index(after: i) }
        }
        return out
    }

    private static func ranges(of s: String, in text: String) -> [Range<String.Index>] {
        var out: [Range<String.Index>] = [], from = text.startIndex
        while let r = text.range(of: s, range: from..<text.endIndex) { out.append(r); from = r.upperBound }
        return out
    }

    private static func firstArgument(_ call: String) -> String {
        var depth = 0, i = call.startIndex
        while i < call.endIndex {
            switch call[i] {
            case "\"": i = endOfString(call, from: i); if i == call.endIndex { return call }
            case "(", "[", "{": depth += 1
            case ")", "]", "}": depth -= 1
            case "," where depth == 0: return String(call[..<i])
            default: break
            }
            i = call.index(after: i)
        }
        return call
    }

    /// Everything inside the bracket at `open`, up to the one that closes it.
    private static func balanced(_ text: String, from open: String.Index) -> String {
        var depth = 0, i = open
        while i < text.endIndex {
            switch text[i] {
            case "\"": i = endOfString(text, from: i); if i == text.endIndex { return "" }
            case "(", "[", "{": depth += 1
            case ")", "]", "}":
                depth -= 1
                if depth == 0 { return String(text[text.index(after: open)..<i]) }
            default: break
            }
            i = text.index(after: i)
        }
        return ""
    }

    /// The closing quote. Quotes inside `\(…)` belong to what is filled in.
    private static func endOfString(_ text: String, from quote: String.Index) -> String.Index {
        var i = text.index(after: quote)
        while i < text.endIndex, text[i] != "\"", text[i] != "\n" {
            if text[i] == "\\" {
                i = text.index(after: i)
                if i < text.endIndex, text[i] == "(" { i = text.index(i, offsetBy: balanced(text, from: i).count + 1) }
            }
            if i < text.endIndex { i = text.index(after: i) }
        }
        return i
    }
}

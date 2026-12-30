import XCTest

/// Rules for the screens that can be checked by reading their source, so they hold for every new one.
final class InterfaceRulesTests: XCTestCase {
    static let folder = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Sources/Beaky")

    private func sources() throws -> [(name: String, text: String)] {
        try FileManager.default.contentsOfDirectory(at: Self.folder, includingPropertiesForKeys: nil).filter { $0.pathExtension == "swift" }
            .map { ($0.lastPathComponent, try String(contentsOf: $0, encoding: .utf8)) }
    }

    /// The plain and link styles show neither the pointing hand nor a hover look. Use big(), little(), WordButton or BareButton.
    func testEveryButtonReactsToThePointer() throws {
        for file in try sources() {
            for style in [".buttonStyle(.plain)", ".buttonStyle(.link)", ".buttonStyle(.borderless)"] {
                XCTAssertFalse(file.text.contains(style), "\(file.name) uses \(style)")
            }
        }
    }

    /// A note between two settings could belong to either. `cell` keeps it with its own, so every note goes through there.
    func testEachNoteInSettingsBelongsToItsSetting() throws {
        let screens = try XCTUnwrap(sources().first { $0.name == "Screens.swift" }).text
        let settings = try XCTUnwrap(screens.components(separatedBy: "struct SettingsScreen").last)
        let small = settings.components(separatedBy: "\n").filter { $0.contains(".font(.small)") }.map { $0.trimmingCharacters(in: .whitespaces) }
        XCTAssertEqual(small.count, 2, "Give the note to row(note:) or cell(note:) instead: \(small)")
        XCTAssertTrue(small.contains { $0.hasPrefix("if let note") } && small.contains { $0.hasPrefix("Text(why)") }, "\(small)")
    }

    /// Not every keyboard shows the symbols, and ⌃ was read as Shift. They stay beside a button's name, as a hint.
    func testSentencesSpellOutKeys() throws {
        let words = try NSRegularExpression(pattern: #""[^"\n]*[⌃⌥⇧⌘][^"\n]*""#), filled = #"\\\([^)]*\)"#
        for file in try sources() where !file.name.hasSuffix("Test.swift") && !file.name.hasPrefix("Flow") {
            for r in words.matches(in: file.text, range: NSRange(file.text.startIndex..., in: file.text)) {
                let said = file.text[Range(r.range, in: file.text)!].replacingOccurrences(of: filled, with: "", options: .regularExpression)
                XCTAssertNil(said.range(of: "[a-z]{2}", options: .regularExpression), "\(file.name): use Command V, or Cmd V where space is tight, in \(said)")
            }
            // Settings shows the symbols beside the words.
            let symbols = file.text.components(separatedBy: "\n").filter { $0.contains("hortcut.rawValue") }
            XCTAssertEqual(symbols, [], "\(file.name): use shortcut.words or shortcut.short")
        }
    }

    /// An answer beside the pointer is odd while Beaky's window is open, so where it goes is decided in one place.
    func testAnswersGoThroughOnePlace() throws {
        for file in try sources() where !file.name.hasSuffix("Test.swift") && !["App.swift", "AppState+Speaking.swift", "FlowWorld.swift"].contains(file.name) {
            for direct in ["showUndo?(", "showNote?(", "showBubble?("] { XCTAssertFalse(file.text.contains(direct), "\(file.name): use offerUndo, reply or tell, not \(direct)") }
            // Pasting closes the window first, so what it says is always for the other app.
            if !["AppState+Pasting.swift", "AppState+Several.swift"].contains(file.name) { XCTAssertFalse(file.text.contains("showToast?("), "\(file.name): use reply") }
        }
    }

    /// Beaky's line about it is replaced by the next one, and in Quiet there is none.
    func testTheListSaysThatItIsPaused() throws {
        let main = try XCTUnwrap(sources().first { $0.name == "MainView.swift" }).text
        let list = try XCTUnwrap(main.components(separatedBy: "struct ListScreen").last?.components(separatedBy: "ForEach(Array(shown").first)
        XCTAssertTrue(list.contains("if s.paused {\n                Notice {") && list.contains("Button(\"Resume\") { s.paused = false }"))
    }

    /// Many people never right-click, so what it offers has to be in sight too, and what takes a copy away is last, far from Paste.
    func testTheMenuOfACopyIsInSight() throws {
        let main = try XCTUnwrap(sources().first { $0.name == "MainView.swift" }).text
        XCTAssertTrue(main.contains(".contextMenu { CopyMenu(clip: clip) }") && main.contains("Menu { CopyMenu(clip: clip) } label:"))
        for file in try sources() { XCTAssertEqual(file.text.components(separatedBy: ".contextMenu").count, file.name == "MainView.swift" ? 2 : 1, file.name) }
        let menu = try XCTUnwrap(main.components(separatedBy: "struct CopyMenu").last?.components(separatedBy: "\n}\n").first)
        XCTAssertTrue(menu.components(separatedBy: "Button(").last?.hasPrefix("\"Forget\")") == true)
        XCTAssertEqual(menu.components(separatedBy: "Divider()").count, 3, "Three groups are still easy to scan")
    }

    /// Words need 4.5 to 1 against what is behind them, and the edge of a control 3 to 1.
    func testColorsAreEasyToRead() throws {
        let style = try XCTUnwrap(sources().first { $0.name == "Style.swift" }).text
        func color(_ name: String) throws -> Double {
            let r = try XCTUnwrap(style.range(of: "\(name) = Color(hex: 0x"), name)
            let hex = try XCTUnwrap(UInt32(style[r.upperBound...].prefix(6), radix: 16))
            let parts = [16, 8, 0].map { shift -> Double in
                let c = Double(hex >> UInt32(shift) & 255) / 255
                return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]
        }
        func ratio(_ a: Double, _ b: Double) -> Double { (max(a, b) + 0.05) / (min(a, b) + 0.05) }
        for back in ["pale", "picked", "sky"] {
            for words in ["ink", "soft", "teal"] { XCTAssertGreaterThanOrEqual(ratio(try color(words), try color(back)), 4.5, "\(words) on \(back)") }
        }
        for words in ["ink", "soft", "teal", "warn"] { XCTAssertGreaterThanOrEqual(ratio(try color(words), 1), 4.5, "\(words) on white") }
        XCTAssertGreaterThanOrEqual(ratio(try color("gold"), try color("ink")), 4.5)
        for back in [1, try color("pale")] { XCTAssertGreaterThanOrEqual(ratio(try color("edge"), back), 3) }
    }
}

import XCTest
@testable import BeakyCore

final class ShortcutTests: XCTestCase {
    /// What people chose in 2.7 and before, exactly as it was saved.
    func testEarlierChoicesStillWork() {
        let saved = ["⌃⌘V": "Control Command V", "⇧⌘V": "Shift Command V", "⌥⌘V": "Option Command V", "⌃⌥V": "Control Option V", "⌃⌘B": "Control Command B"]
        for (raw, words) in saved {
            XCTAssertEqual(Shortcut(rawValue: raw)?.words, words)
            XCTAssertEqual(Shortcut(rawValue: raw)?.rawValue, raw)
        }
        XCTAssertEqual(Shortcut.earlier.map(\.key), [9, 9, 9, 9, 11])
    }

    func testYourOwnIsSavedWithItsKey() {
        for s in [Shortcut(key: 40, cap: "k", shift: true, command: true), Shortcut(key: 49, cap: " ", control: true, option: true), Shortcut(key: 27, cap: "ß", control: true, option: true, shift: true, command: true)] {
            XCTAssertEqual(Shortcut(rawValue: s.rawValue), s, s.rawValue)
        }
        XCTAssertEqual(Shortcut(key: 40, cap: "k", shift: true, command: true).words, "Shift Command K")
        XCTAssertEqual(Shortcut(key: 40, cap: "k", control: true, option: true).short, "Ctrl Opt K")
        for bad in ["", "V", "⌘C 8", "⌃⌘V x", "⌃⌘K 900", "⌃⌘ 40"] { XCTAssertNil(Shortcut(rawValue: bad), bad) }
    }

    func testKeysThatWouldBreakOtherAppsAreRefused() {
        XCTAssertNotNil(Shortcut(key: 8, cap: "c", command: true).refusal, "Command C is everybody's")
        XCTAssertNotNil(Shortcut(key: 8, cap: "c", option: true, shift: true).refusal, "macOS may ignore it")
        XCTAssertNotNil(Shortcut(key: 126, cap: "\u{F700}", control: true, command: true).refusal, "An arrow has no letter")
        XCTAssertNotNil(Shortcut(key: 36, cap: "\r", control: true, command: true).refusal)
        XCTAssertNil(Shortcut(key: 45, cap: "n", control: true, command: true).refusal, "Beaky no longer needs that one itself")
        for s in Shortcut.earlier { XCTAssertNil(s.refusal, s.words) }
    }

    func testOnesThatPeopleKnowComeWithAWord() {
        XCTAssertTrue(Shortcut(key: 21, cap: "4", shift: true, command: true).caution?.contains("screenshot") == true)
        XCTAssertNotNil(Shortcut(key: 49, cap: " ", control: true, command: true).caution)
        XCTAssertNil(Shortcut.usual.caution)
        XCTAssertNil(Shortcut(key: 40, cap: "k", control: true, command: true).caution)
    }
}

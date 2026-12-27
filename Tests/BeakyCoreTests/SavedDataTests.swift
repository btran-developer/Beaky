import XCTest
@testable import BeakyCore

/// Files written by released versions must always open. Each release that changes what is saved adds its own files to
/// `Saved`. Never edit one to make a test pass: people have the old ones on their Macs.
final class SavedDataTests: XCTestCase {
    private func saved(_ name: String) throws -> Data {
        try Data(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("Saved/\(name)"))
    }

    func testHistoryFrom05() throws {
        let clips = try JSONDecoder().decode([Clip].self, from: saved("history-0.5.json"))
        XCTAssertEqual(clips.map(\.kind), [.code, .link, .text, .image])
        XCTAssertEqual(clips.map(\.source), ["Terminal", nil, "Notes", "Preview"])
        let nest = clips[2]
        XCTAssertTrue(nest.pinned)
        XCTAssertEqual(nest.pasteCount, 1)
        XCTAssertEqual(nest.rtf, Data([1, 2, 3]))
        XCTAssertEqual(nest.copiedAt, Date(timeIntervalSince1970: 1_798_200_001))
        XCTAssertEqual(clips[3].imageFile, "00ff.picture")
    }
    func testHabitsFrom05() throws {
        var h = try JSONDecoder().decode(Habits.self, from: saved("habits-0.5.json"))
        XCTAssertTrue(h.does(Route(from: "Safari", to: "Notes", kind: .link)))
        for _ in 0..<5 { XCTAssertNil(h.saw(Route(from: "Mail", to: "Notes", kind: .text), cleaned: true), "it was declined") }
        XCTAssertNil(h.saw(Route(from: "A", to: "B", kind: .code), cleaned: true))
        XCTAssertNotNil(h.saw(Route(from: "A", to: "B", kind: .code), cleaned: true), "the first of three was saved")
    }
    /// Every field survives, so a new one can't be left out of `Clip.init(from:)`.
    func testEveryFieldComesBack() throws {
        var c = Clip(kind: .image, text: "words", rtf: Data([1]), imageFile: "a.picture", source: "Mail", copiedAt: Date(timeIntervalSince1970: 1), secretLabel: "x")
        (c.pinned, c.pasteCount, c.notSecret, c.name) = (true, 4, true, "Home address")
        let data = try JSONEncoder().encode(c)
        XCTAssertEqual(try JSONDecoder().decode(Clip.self, from: data), c)
        XCTAssertEqual((try JSONSerialization.jsonObject(with: data) as? [String: Any])?.count, Mirror(reflecting: c).children.count, "give the new field a value above")
    }
    func testAppsLeftAloneFrom21() throws {
        let apps = IgnoredApps(saved: String(decoding: try saved("ignored-2.1.json"), as: UTF8.self))
        XCTAssertEqual(apps.apps, [IgnoredApp(name: "Passwords", bundle: "com.apple.Passwords"), IgnoredApp(name: "Old Terminal", bundle: nil)])
    }
    func testNewsSwitchedOffFrom22() throws {
        let off = Silenced(saved: String(decoding: try saved("silenced-2.2.txt"), as: UTF8.self))
        XCTAssertEqual(off.news, [.secret, .answer, .habit, .agent])
    }

    /// The first version with names. An older Beaky reads this file too, and leaves the names out.
    func testHistoryFrom24() throws {
        let clips = try JSONDecoder().decode([Clip].self, from: saved("history-2.4.json"))
        XCTAssertEqual(clips.map(\.name), ["Home address", nil])
        XCTAssertEqual(clips.map(\.pinned), [true, false])
        XCTAssertEqual(clips.map(\.text), ["14 Harbour Lane, Unit 3", "git status"])
    }

    func testNamesThatAreSaved() {
        XCTAssertEqual([ClipKind.text, .link, .image, .code, .secret].map(\.rawValue), ["text", "link", "image", "code", "secret"])
        XCTAssertEqual([SetupStep.history, .paste, .tryIt].map(\.rawValue) + [SetupStep.done], [1, 2, 3, 4])
        XCTAssertEqual([Tip.compare, .gather].map(\.rawValue), ["compare", "gather"])
    }
}

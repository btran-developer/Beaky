import XCTest
@testable import BeakyCore

final class AgentSkillTests: XCTestCase {
    private var home = ""
    private let files = FileManager.default
    override func setUpWithError() throws {
        home = files.temporaryDirectory.appendingPathComponent("beaky-skill-\(UUID())").path
        try files.createDirectory(atPath: home, withIntermediateDirectories: true)
    }
    override func tearDown() { try? files.removeItem(atPath: home) }

    private func skill(_ command: String = "/Apps/It's Beaky.app/beaky-tray") -> AgentSkill { AgentSkill(home: home, command: command) }
    private func path(_ place: String) -> String { "\(home)/\(place)/skills/beaky/SKILL.md" }
    private func make(_ folder: String) throws { try files.createDirectory(atPath: "\(home)/\(folder)", withIntermediateDirectories: true) }

    func testConnectAndDisconnect() throws {
        try make(".claude")
        XCTAssertEqual(skill().state, .missing)
        XCTAssertNil(skill().connect())
        XCTAssertEqual(skill().state, .connected)
        XCTAssertFalse(files.fileExists(atPath: path(".agents")), "There is no other agent here")
        XCTAssertTrue(try String(contentsOfFile: path(".claude"), encoding: .utf8).contains(#"'/Apps/It'\''s Beaky.app/beaky-tray' list"#))
        XCTAssertNil(skill().disconnect())
        XCTAssertEqual(skill().state, .missing)
        XCTAssertFalse(files.fileExists(atPath: "\(home)/.claude/skills/beaky"))
        XCTAssertTrue(files.fileExists(atPath: "\(home)/.claude/skills"))
    }
    func testEveryAgentThatIsHere() throws {
        try make(".claude")
        XCTAssertNil(skill().connect())
        try make(".agents")
        XCTAssertEqual(skill().state, .outdated)
        XCTAssertNil(skill().connect())
        XCTAssertEqual(skill().state, .connected)
        XCTAssertTrue(files.fileExists(atPath: path(".agents")))
    }
    func testWithoutAnyAgent() {
        XCTAssertNil(skill().connect())
        XCTAssertTrue(files.fileExists(atPath: path(".agents")) && !files.fileExists(atPath: "\(home)/.claude"))
    }
    func testAnotherBeakyIsReplaced() throws {
        try make(".claude")
        XCTAssertNil(skill("/old/beaky-tray").connect())
        XCTAssertEqual(skill().state, .outdated)
        XCTAssertNil(skill().connect())
        XCTAssertEqual(skill().state, .connected)
    }
    func testAnUpdateRenewsIt() throws {
        try make(".claude")
        XCTAssertFalse(skill().renew(), "Nobody connected it")
        XCTAssertEqual(skill().state, .missing)
        let file = URL(fileURLWithPath: path(".claude"))
        XCTAssertNil(skill().connect())
        XCTAssertFalse(skill().renew(), "It is new already")
        let earlier = AgentSkill.signed(#"`'/Apps/It'\''s Beaky.app/beaky-tray' list` is all it could do."# + "\n")
        try Data(earlier.utf8).write(to: file)
        XCTAssertTrue(skill().renew())
        XCTAssertEqual(skill().state, .connected)
        for other in [skill("/old/beaky-tray").text, earlier + "mine"] {
            try Data(other.utf8).write(to: file)
            XCTAssertFalse(skill().renew(), "Another Beaky's, or changed by somebody")
            XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), other)
        }
    }
    func testNothingElseIsTouched() throws {
        try make(".claude/skills/beaky")
        try Data("mine".utf8).write(to: URL(fileURLWithPath: path(".claude")))
        XCTAssertTrue(skill().connect()?.contains("~/.claude/skills/beaky") == true)
        XCTAssertTrue(skill().disconnect()?.contains("changed") == true)
        XCTAssertEqual(try String(contentsOfFile: path(".claude"), encoding: .utf8), "mine")
    }
    func testEveryCommandInItWorks() throws {
        let used = Set(Pattern(#"beaky-tray' (\w+)"#).ranges(in: skill().text).map { String(skill().text[$0].split(separator: " ").last ?? "") })
        XCTAssertEqual(used, ["list", "read", "picture", "give", "manual"])
        for command in used { XCTAssertTrue(TrayCommand.usage.contains("beaky-tray \(command) "), command) }
    }
    /// Agents choose by the first lines, and take no longer description than this.
    func testAgentsCanReadIt() {
        let lines = skill().text.components(separatedBy: "\n")
        XCTAssertEqual([lines[0], lines[1], lines[3]], ["---", "name: beaky", "---"])
        XCTAssertTrue(lines[2].hasPrefix("description: ") && lines[2].count < 1_000)
    }
}

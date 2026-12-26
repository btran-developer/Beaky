import XCTest
@testable import BeakyCore

final class InstallTests: XCTestCase {
    func testOnlyADownloadIsTemporary() {
        XCTAssertTrue(InstallPlace.isTemporary("/private/var/folders/x/T/AppTranslocation/ABC/d/Beaky.app", readOnly: true))
        XCTAssertTrue(InstallPlace.isTemporary("/Volumes/Drag Beaky to Applications/Beaky.app", readOnly: true))
        XCTAssertFalse(InstallPlace.isTemporary("/Applications/Beaky.app", readOnly: false))
        XCTAssertFalse(InstallPlace.isTemporary("/Users/maya/Applications/Beaky.app", readOnly: false))
        XCTAssertFalse(InstallPlace.isTemporary("/Volumes/Data/Applications/Beaky.app", readOnly: false), "an app kept on another disk is fine")
    }

    func testThePermissionHasItsNameOnEachMacOS() {
        for (major, minor, name, asks) in [(14, 0, "Accessibility", true), (26, 7, "Accessibility", true),
                                           (27, 0, "Device Control and Data Access", true), (27, 2, "Device Control and Data Access", true),
                                           (27, 3, "System & App Protection Override", false), (28, 0, "System & App Protection Override", false)] {
            let list = PasteList(major: major, minor: minor)
            XCTAssertEqual(list.name, name, "\(major).\(minor)")
            XCTAssertEqual(list.asksItself, asks, "\(major).\(minor)")
            XCTAssertTrue(list.steps[0].contains(name))
            XCTAssertEqual(list.comfort == nil, asks)
        }
    }

    func testAnUpdateWaitsForAQuietMoment() {
        var quiet = UpdateMoment()
        quiet.idle = UpdateMoment.longEnough
        XCTAssertTrue(quiet.isQuiet)
        for busy in [\UpdateMoment.windowOpen, \.settingUp, \.paused, \.secrets, \.gathering, \.trayOpen, \.answerDue] {
            var m = quiet
            m[keyPath: busy] = true
            XCTAssertFalse(m.isQuiet)
        }
        quiet.historyOpen = false
        XCTAssertFalse(quiet.isQuiet, "copies that are only in memory would be lost")
        quiet.historyOpen = true
        quiet.idle = UpdateMoment.longEnough - 1
        XCTAssertFalse(quiet.isQuiet)
    }

    func testAnAnswerIsDueForAnHourAfterCopyForAI() {
        var a = Answers()
        let now = Date()
        XCTAssertFalse(a.due(at: now))
        a.sent("Hello Person 1", with: StandInTable(), at: now)
        XCTAssertTrue(a.due(at: now + 60))
        XCTAssertFalse(a.due(at: now + Answers.putBackFor))
    }

    func testStepsAreCountedWithoutTheOneThatWasSkipped() {
        XCTAssertEqual(SetupStep.tryIt.place(historyAsked: true), "Step 3 of 3")
        XCTAssertEqual(SetupStep.paste.place(historyAsked: false), "Step 1 of 2")
        XCTAssertEqual(SetupStep.tryIt.place(historyAsked: false), "Step 2 of 2")
    }
}

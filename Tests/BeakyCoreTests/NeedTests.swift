import XCTest
@testable import BeakyCore

final class NeedTests: XCTestCase {
    func testNothingWhileAllIsWell() {
        XCTAssertEqual(Need.all(canPaste: true, wentToAllow: false, key: .open), [])
        XCTAssertEqual(Need.all(canPaste: true, wentToAllow: true, key: .open), [], "Pasting works, so there is no reason to reopen")
    }

    func testEachThingThatIsOff() {
        XCTAssertEqual(Need.all(canPaste: false, wentToAllow: false, key: .open), [.allowPasting])
        XCTAssertEqual(Need.all(canPaste: false, wentToAllow: true, key: .open), [.reopen])
        XCTAssertEqual(Need.all(canPaste: true, wentToAllow: false, key: .asking), [.answerKeychain])
        XCTAssertEqual(Need.all(canPaste: true, wentToAllow: false, key: .missing), [.allowHistory])
        XCTAssertEqual(Need.all(canPaste: false, wentToAllow: false, key: .missing), [.allowPasting, .allowHistory])
        XCTAssertEqual(Need.all(canPaste: true, wentToAllow: false, key: .open, unsaved: true), [.saveAgain])
        XCTAssertEqual(Need.all(canPaste: true, wentToAllow: false, key: .missing, unsaved: true), [.allowHistory], "Without the key there is one reason, not two")
    }

    /// Settings went on promising a weekly check after it was switched off.
    func testTheUpdateNoteFollowsTheSwitch() {
        XCTAssertTrue(UpdateNote.words(weekly: true).contains("Once a week"))
        XCTAssertFalse(UpdateNote.words(weekly: false).contains("week"))
    }
}

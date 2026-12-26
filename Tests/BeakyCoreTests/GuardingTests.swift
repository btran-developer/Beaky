import XCTest
@testable import BeakyCore

final class SecretCareTests: XCTestCase {
    func testWhenASecretComesOffTheClipboard() {
        XCTAssertEqual(SecretCare(strict: false), .mark)
        XCTAssertEqual(SecretCare(strict: true), .takeOff)
        XCTAssertEqual(SecretCare(strict: false, calledByYou: true), .takeOff)
    }
}

final class SecretNoticeTests: XCTestCase {
    func testHowBeakySaysIt() {
        XCTAssertEqual(SecretNotice(wanted: true, quiet: false), .bubble)
        XCTAssertEqual(SecretNotice(wanted: true, quiet: true), .note)
        XCTAssertNil(SecretNotice(wanted: false, quiet: false))
        XCTAssertNil(SecretNotice(wanted: false, quiet: true))
    }
    func testItSaysHowToPasteAndForHowLong() {
        XCTAssertEqual(SecretNotice.words("Control Command V"), "Command V won’t paste it. Press Control Command V within a minute.")
    }
}

final class MarkedSecretTests: XCTestCase {
    let t0 = Date(timeIntervalSince1970: 1_000_000)

    func testACopyYouCallASecretIsTreatedAsOne() {
        var h = History()
        let a = h.add(Clip(kind: .text, text: "Summer2024!", copiedAt: t0))
        h.setPinned(a.id, true)
        h.add(Clip(kind: .text, text: "lunch", copiedAt: t0 + 5))
        XCTAssertEqual(h.markSecret(a.id, now: t0 + 500)?.id, a.id)
        XCTAssertEqual(h.saved.map(\.text), ["lunch"])
        XCTAssertFalse(h.clips[0].title.contains("Summer"))
        XCTAssertTrue(h.find("Summer").isEmpty)
        h.purge(now: t0 + 559); XCTAssertEqual(h.clips.count, 2)
        h.purge(now: t0 + 560); XCTAssertEqual(h.clips.map(\.text), ["lunch"])
    }
    func testCopyingItAgainKeepsItASecret() {
        var h = History()
        let a = h.add(Clip(kind: .text, text: "Summer2024!", copiedAt: t0))
        _ = h.markSecret(a.id, now: t0 + 1)
        XCTAssertEqual(h.add(Clip(kind: .text, text: "Summer2024!", copiedAt: t0 + 2)).kind, .secret)
        XCTAssertTrue(h.saved.isEmpty)
    }
    func testYouCanChangeYourMindBothWays() {
        var h = History()
        let a = h.add(Clip(kind: .text, text: "Summer2024!", copiedAt: t0))
        _ = h.markSecret(a.id, now: t0); h.notSecret(a.id)
        XCTAssertEqual(h.clips[0].kind, .text)
        XCTAssertEqual(h.markSecret(a.id, now: t0)?.kind, .secret)
        XCTAssertEqual(h.add(Clip(kind: .text, text: "Summer2024!", copiedAt: t0)).kind, .secret)
    }
    func testPicturesCanNotBeCalledSecrets() {
        var h = History()
        let p = h.add(Clip(kind: .image, text: "codes", imageFile: "a", copiedAt: t0))
        XCTAssertNil(h.markSecret(p.id, now: t0))
        XCTAssertEqual(h.clips[0].kind, .image)
    }
}

final class IgnoredAppsTests: XCTestCase {
    func testWhichCopiesAreLeftAlone() {
        var list = IgnoredApps()
        XCTAssertFalse(list.ignores(name: "Safari", bundle: "com.apple.Safari"))
        XCTAssertFalse(list.ignores(name: nil))
        list.add(IgnoredApp(name: "Safari", bundle: "com.apple.Safari"))
        list.add(IgnoredApp(name: "Bank", bundle: nil))
        XCTAssertTrue(list.ignores(name: "Safari en français", bundle: "com.apple.Safari"))
        XCTAssertFalse(list.ignores(name: "Safari", bundle: "com.example.other"))
        XCTAssertTrue(list.ignores(name: "Bank", bundle: "com.example.bank"))
        XCTAssertFalse(list.ignores(name: nil))
        XCTAssertFalse(list.ignores(name: "Mail", bundle: "com.apple.mail"))
    }
    func testTheListIsKept() {
        var list = IgnoredApps()
        for n in ["Safari", "bank", "Safari"] { list.add(IgnoredApp(name: n, bundle: nil)) }
        XCTAssertEqual(list.apps.map(\.name), ["bank", "Safari"])
        XCTAssertEqual(IgnoredApps(saved: list.saved), list)
        XCTAssertTrue(IgnoredApps(saved: "").apps.isEmpty)
        list.remove(list.apps[0])
        XCTAssertEqual(IgnoredApps(saved: list.saved).apps.map(\.name), ["Safari"])
    }
}

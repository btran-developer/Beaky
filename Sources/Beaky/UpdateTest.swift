import AppKit
import CryptoKit
import BeakyCore

/// What the made-up Beaky of `scripts/rehearse.sh` does instead of being Beaky: the old one updates itself, using the same
/// code as the real thing, and the new one shows that it came back. It has a bundle identifier of its own, so macOS gives
/// it other settings and files, and it never reaches your clipboard, your Keychain or your shortcut.
@MainActor
enum UpdateTest {
    static let wanted = Bundle.main.bundleIdentifier == "app.beaky.Rehearsal"
    private static var state: AppState?, updates: Updates?

    static func run() -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if Bundle.main.object(forInfoDictionaryKey: "BeakyRehearsal") as? String == "new" {
            // Staying open is how the script sees that it came back by itself.
            if !Updates.cameBackByItself() { exit(1) }
        } else {
            var mac = Mac()
            mac.board = NSPasteboard(name: .init("beaky-rehearsal"))
            mac.tray = NSPasteboard(name: .init("beaky-rehearsal-tray"))
            mac.trayBack = NSPasteboard(name: .init("beaky-rehearsal-back"))
            mac.mayPaste = { true }
            mac.idle = { 600 }
            let s = AppState(vault: Vault(folder: FileManager.default.temporaryDirectory.appendingPathComponent("beaky-rehearsal"), key: nil), mac: mac)
            s.historyOpened(with: SymmetricKey(size: .bits256))
            state = s
            updates = Updates(state: s) { false }
            updates?.lookQuietly()
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 240) { exit(0) }
        app.run()
        exit(0)
    }
}

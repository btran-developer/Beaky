import Foundation
import BeakyCore

/// Keeping secrets off the Mac's clipboard and out of the history.
extension AppState {
    /// Call it for a secret that is on the clipboard now.
    func guardClipboard(for clip: Clip, _ care: SecretCare) {
        secretOnBoard = (clip.id, clipboard.guardSecret(care))
    }

    /// A secret that Beaky forgot, however that came about, must not stay on the clipboard.
    func wipeForgotten() {
        guard let s = secretOnBoard, !history.clips.contains(where: { $0.id == s.id }) else { return }
        clipboard.wipeSecret()
        secretOnBoard = nil
    }

    /// You know better: hides a copy that Beaky took for an ordinary one. It leaves the disk and the clipboard now,
    /// and Beaky can still paste it once in the next minute.
    func thisIsASecret(_ clip: Clip) {
        guard let secret = history.markSecret(clip.id) else { return }
        if clipboard.board.string(forType: .string) == clip.text { guardClipboard(for: secret, SecretCare(strict: strict, calledByYou: true)) }
        waysBack.clear() // one of them could bring its words back as an ordinary copy
        picks.removeAll { $0 == clip.id }
        gathering?.remove(clip.id)
        if trayClips.contains(clip.id) { takeOffTray(clip.id) }
        saveNow()
        say(.guarding, "Hidden. I will forget it in a minute.")
    }

    /// Quitting must not leave a secret behind that Beaky promised to wipe.
    func quitting() {
        clipboard.wipeSecret()
        closeTray()
        saveNow()
    }

    // MARK: Apps to leave alone

    var ignored: IgnoredApps {
        get { IgnoredApps(saved: ignoredSaved) }
        set { ignoredSaved = newValue.saved }
    }

    /// Open apps that are not on the list yet.
    var appsToIgnore: [IgnoredApp] {
        let now = ignored
        return mac.openApps().filter { !now.ignores(name: $0.name, bundle: $0.bundle) }.sorted { $0.name.lowercased() < $1.name.lowercased() }
    }

    func ignore(_ name: String) {
        ignore(mac.openApps().first { $0.name == name } ?? IgnoredApp(name: name, bundle: nil))
    }

    func ignore(_ app: IgnoredApp) {
        ignored.add(app)
        offerUndo("I will leave \(app.name) alone. Earlier copies stay.") { [weak self] in self?.stopIgnoring(app) }
    }

    func stopIgnoring(_ app: IgnoredApp) { ignored.remove(app) }
}

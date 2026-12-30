import AppKit
import BeakyCore
import Sparkle

/// What Settings needs to know about updates.
@MainActor
protocol Updating: AnyObject {
    var isOn: Bool { get set }
    func checkNow()
}

extension AppState {
    var updateNote: String { UpdateNote.words(weekly: updater?.isOn == true) }

    /// Everything a restart could lose or interrupt.
    func updateMoment(windowOpen: Bool) -> UpdateMoment {
        var m = UpdateMoment()
        m.windowOpen = windowOpen
        m.settingUp = setup != nil
        m.paused = paused
        m.secrets = history.clips.contains { $0.kind == .secret }
        m.gathering = gathering != nil
        m.trayOpen = trayCloses != nil
        m.answerDue = intake.answers.due()
        m.historyOpen = safe == .open && !unsaved
        m.idle = mac.idle()
        return m
    }
}

/// Keeps Beaky up to date with Sparkle, the updater most Mac apps outside the App Store use. This is the only file that
/// may reach it. Beaky itself still has no network permission: Sparkle's separate downloader fetches the update.
/// Each update has to carry the signature made with the maker's private key, or it is thrown away.
@MainActor
final class Updates: NSObject, Updating, SPUUpdaterDelegate {
    private let state: AppState
    private let windowOpen: () -> Bool
    private var controller: SPUStandardUpdaterController?
    private var waiting: Timer?

    /// Nil in a build without an address for updates, such as one you made yourself.
    init?(state: AppState, windowOpen: @escaping () -> Bool) {
        self.state = state
        self.windowOpen = windowOpen
        super.init()
        guard Bundle.main.object(forInfoDictionaryKey: "SUFeedURL") != nil else { return nil }
        controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: self, userDriverDelegate: nil)
    }

    var isOn: Bool {
        get { controller?.updater.automaticallyChecksForUpdates ?? false }
        set {
            controller?.updater.automaticallyChecksForUpdates = newValue
            controller?.updater.automaticallyDownloadsUpdates = newValue
        }
    }

    func checkNow() { controller?.checkForUpdates(nil) }

    /// The weekly check, now.
    func lookQuietly() { controller?.updater.checkForUpdatesInBackground() }

    /// The update is ready. It goes in at the first quiet moment, or when Beaky quits if that is sooner.
    nonisolated func updater(_ updater: SPUUpdater, willInstallUpdateOnQuit item: SUAppcastItem, immediateInstallationBlock install: @escaping () -> Void) -> Bool {
        MainActor.assumeIsolated {
            waiting?.invalidate()
            waiting = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, self.state.updateMoment(windowOpen: self.windowOpen()).isQuiet else { return }
                    self.waiting?.invalidate()
                    Preferences.store.set(true, forKey: "updatedByItself")
                    install()
                }
            }
        }
        return true
    }

    /// True once, on the launch right after an update that nobody asked for.
    static func cameBackByItself() -> Bool {
        defer { Preferences.store.removeObject(forKey: "updatedByItself") }
        return Preferences.store.bool(forKey: "updatedByItself")
    }
}

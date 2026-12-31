import AppKit
import Combine
import ServiceManagement
import SwiftUI
import BeakyCore

enum Mood: String { case perched, curious, carry, guarding = "guard", alarm, sleep, pebble }

/// Where the window opens.
enum OpenAt: String, CaseIterable {
    case pointer, menuBar
    var words: String { self == .pointer ? "At the pointer" : "Under the menu bar icon" }
}

/// Whether the saved history could be opened with the key in the Keychain.
enum Safe { case locked, opening, open, refused }

enum Screen {
    case list, setup, tray
    case reshape(Clip, Reshape, String?)
    case clean(Clip, Cleaned)
    case gather
    case careful(String, Risk, source: String?)
    case standIns(Clip)
    case swap(SwapAlarm)
    case compare(Comparison, Clip, Clip)
    case tidy
    case name(Clip)
    case edit(Clip)
    case settings
}

/// What Beaky knows right now, and what the screens can ask it to do. The rules themselves are in BeakyCore, and each
/// `AppState+` file carries them out for one subject. macOS is only reached through `mac`, so `Flows` can stand in for it.
@MainActor
final class AppState: ObservableObject {
    @Published var history: History { didSet { startOver() } }
    @Published var screen: Screen = .list { didSet { stopRecording() } }
    @Published var query = "" { didSet { if query != oldValue { typedLast = !query.isEmpty } } }
    @Published var filter: ClipFilter = .all
    /// Goes up when Command F asks for the search box.
    @Published var finding = 0
    @Published var selected: UUID?
    @Published var mood: Mood = .perched
    @Published var line = ""
    @Published var gathering: Gathering?
    /// The copy you are fixing. See `AppState+Editing`.
    @Published var draft: Draft?
    /// Pasting from the stack has begun, so the open shortcut pastes the next item.
    @Published var stackLoaded = false
    /// Rows picked with ⌘-click or ⇧-click, in the order picked.
    @Published var picks: [UUID] = []
    @Published var tidyRows: [History.TidyRow] = []
    @Published var paused = false { didSet { greet() } }
    @Published var canPaste: Bool
    /// Set when pasting starts working while Beaky is open, so the setup card can show it working.
    @Published var justAllowed = false
    /// Switched on in System Settings, but macOS only tells Beaky after it is reopened.
    @Published var needsReopen = false
    /// You went to switch it on, so Beaky offers to reopen. Kept between launches, so the next one can show that it works.
    @Published var sentToSettings = false
    /// You chose to press ⌘V yourself, so the list stops offering. Settings still does.
    @Published var pasteSkipped = Preferences.store.bool(forKey: "pasteSkipped")
    /// Whether the last test paste landed. Nil before one, and while it runs.
    @Published var tryLanded: Bool?
    @Published var setup: SetupStep?
    /// Opened straight from the download. See `holdUntilMoved`.
    @Published var misplaced = false
    /// The Keychain step is shown only when macOS may have a question about the key.
    @AppStorage("historyAsked", store: Preferences.store) var historyAsked = true
    @Published var safe: Safe = .locked
    /// The last save failed, so what is new would be lost on quitting. Beaky tries again each minute.
    @Published var unsaved = false
    /// The history from before could not be read, and Beaky started a new one.
    @Published var startedOver = false
    @Published var tryText = ""
    @Published var tip: Tip?
    /// The app that a paste would go to now.
    @Published var goesTo: String?
    /// The warning on screen came because you copied something, and not because you wanted to paste it.
    @Published var askedOnCopy = false
    /// The copies that the text in the warning was put together from.
    var askedParts: [Clip] = []
    @AppStorage("tipsShown", store: Preferences.store) var tipsShown = ""
    /// Screens whose first-time line was shown.
    @AppStorage("seen", store: Preferences.store) var seen = ""
    /// Set while drawing pictures of the screens, so first-time lines show and your own settings stay as they are.
    var drawing = false
    @Published var manualPage = ManualPage.start
    var showManual: (() -> Void)?
    func openManual(_ page: ManualPage) { manualPage = page; showManual?() }
    /// Pasting worked on this Mac before. If it stops, macOS most likely forgot after a rebuild.
    @AppStorage("pasteWasAllowed", store: Preferences.store) var pasteWasAllowed = false
    /// An agent has used the tray before, so how to connect one is folded away.
    /// Whether a person's agents know the tray, and what went wrong when that was to change.
    @Published var agents = AgentSkill.State.missing
    @Published var agentProblem: String?
    @AppStorage("pasteAsked", store: Preferences.store) var pasteAsked = false
    /// The time that the window shows. It stands still while the window is closed, so nothing is drawn for nobody.
    @Published var now = Date()
    /// Whether a copy's menu offers what the AI in macOS can do.
    @Published var canReshape = false

    // The agent tray. In memory only.
    @Published var trayClips: [UUID] = []
    /// When the tray closes by itself. Nil while it is closed.
    @Published var trayCloses: Date?
    @Published var trayLog: [TrayEvent] = []
    @Published var handedBack: [TrayEvent] = []
    var backSeen = -1

    @Published var habits = Habits()
    @Published var habitOffer: Habit?
    /// A picture is being dragged, so the window shows where to drop it.
    @Published var dropReady = false
    var reshapeCount = 0

    // Stand-ins for the clip on screen.
    @Published var aiText = ""
    @Published var aiTable = StandInTable()
    @Published var alsoHide: [String] = []
    @Published var leaveAlone: Set<String> = []

    @AppStorage("shortcut", store: Preferences.store) var shortcut = Shortcut.usual { willSet { objectWillChange.send() } didSet { shortcutHeard = false; onShortcut?() } }
    /// Set when the shortcut reaches Beaky, so Settings can show that it works.
    @Published var shortcutHeard = false
    @Published var shortcutTaken = false
    /// Settings waits for you to press the new shortcut. The old one is off for as long, so that you can press that one too.
    @Published var recording = false { didSet { if recording != oldValue { onShortcut?() } } }
    /// Why the keys you just pressed won't do.
    @Published var recordingProblem: String?
    /// Nil in a build that does not update itself.
    var updater: Updating?
    var onShortcut: (() -> Void)?
    var stopListening: (() -> Void)?

    @AppStorage("quiet", store: Preferences.store) var quiet = false { willSet { objectWillChange.send() } }
    /// A recognized secret comes off the clipboard at once, so only Beaky can paste it.
    @AppStorage("strict", store: Preferences.store) var strict = false { willSet { objectWillChange.send() } }
    /// Read it through `silenced`.
    @AppStorage("silenced", store: Preferences.store) var silencedSaved = "" { willSet { objectWillChange.send() } }
    @AppStorage("ignoredApps", store: Preferences.store) var ignoredSaved = "" { willSet { objectWillChange.send() } }
    @AppStorage("openAt", store: Preferences.store) var openAt = OpenAt.pointer { willSet { objectWillChange.send() } }
    @AppStorage("eveningTidy", store: Preferences.store) var eveningTidy = false { willSet { objectWillChange.send() } }
    /// In minutes after midnight.
    @AppStorage("tidyFrom", store: Preferences.store) var tidyFrom = History.usualTidyTime { willSet { objectWillChange.send() } }
    @AppStorage("lastTidy", store: Preferences.store) var lastTidy = 0.0
    @AppStorage("keepDays", store: Preferences.store) var keepDays = 30 { didSet { objectWillChange.send(); history.keepFor = Double(keepDays) * 86_400; changed() } }

    let mac: Mac
    let clipboard: Clipboard
    let vault: Vault
    var showPanel: ((_ quietly: Bool) -> Void)?
    var hidePanel: (() -> Void)?
    /// What shows at the bottom of the window. See `reply`, `offerUndo` and `tell`.
    @Published var replies = NoteLine()
    var replyCount = 0
    /// What Command Z undoes. See `offerUndo`.
    var waysBack = WaysBack()
    /// You typed in the search box after the last thing that can be undone, so Command Z is about the words.
    var typedLast = false
    /// Whether you are in Beaky, which decides where a message shows.
    var window: () -> BeakyWindow = { .closed }
    /// A short note beside the pointer, for when you are back in another app. It shows even in Quiet mode.
    var showToast: ((String) -> Void)?
    /// Beaky itself, coming out from under the menu bar with a speech bubble. Use `tell`, which asks your settings first.
    var showBubble: ((Message, (() -> Void)?) -> Void)?
    /// The note beside the pointer with an Undo button.
    var showUndo: ((String, @escaping () -> Void) -> Void)?
    /// News in Quiet, as such a note.
    var showNote: ((Note) -> Void)?
    var intake = Intake() { didSet { startOver() } }
    /// The secret that Beaky saw arrive, so it can be wiped from the clipboard when it is forgotten, or put back if it was none.
    var secretOnBoard: (id: UUID, was: Clipboard.Contents)?
    /// Pictures copied before the Keychain answered, or that could not be written yet.
    var waitingPictures: [(png: Data, source: String?, at: Date)] = []
    var trusted: Set<String> = []
    private var saveTask: Task<Void, Never>?
    private var tick: Timer?

    init(vault: Vault = .standard(), mac: Mac = Mac()) {
        self.vault = vault
        self.mac = mac
        clipboard = Clipboard(mac: mac)
        canPaste = mac.mayPaste()
        history = History()
        history.keepFor = Double(Preferences.store.object(forKey: "keepDays") as? Int ?? 30) * 86_400
        clipboard.onCopy = { [weak self] in self?.copied($0) }
        if canPaste { pasteWasAllowed = true }
        greet()
    }

    func start() {
        if holdUntilMoved() { return }
        beginSetup()
        publishTray() // clears a tray left behind by a crash
        clipboard.start()
        tick = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.everySecond() }
        }
    }

    // MARK: What the list asks at every drawing

    struct Search: Hashable { let query: String, filter: ClipFilter }
    /// Each is worked out once, and again after a change in the history or in what an AI was given.
    /// The history also clears them, so that a forgotten secret is gone from here too.
    private(set) var found = Remembered<Search, [Clip]>(), guessed = Remembered<Search, [Clip]>(), fitting = Remembered<UUID, Suggested?>(), answers = Remembered<UUID, Bool>()

    private func startOver() { found.clear(); guessed.clear(); fitting.clear(); answers.clear() }

    /// Copies that hold the words typed. When none does, the closest to a description.
    var shown: [Clip] { exact.isEmpty && !query.isEmpty ? guesses : exact }

    var guessing: Bool { !query.isEmpty && exact.isEmpty && !guesses.isEmpty }

    private var exact: [Clip] { found.answer(to: Search(query: query, filter: filter)) { history.find(query, in: filter) } }

    private var guesses: [Clip] {
        guessed.answer(to: Search(query: query, filter: filter)) {
            Ask(query, apps: Array(Set(history.clips.compactMap(\.source)))).best(in: history.find("", in: filter), near: mac.near)
        }
    }

    /// The tidy-up to highlight for a copy.
    func suggested(for c: Clip) -> Suggested? { fitting.answer(to: c.id) { Suggest.action(for: c.text, kind: c.kind) } }

    /// Whether a copy is an AI's answer that gets its real details back.
    func isAnswer(_ c: Clip) -> Bool { c.kind != .secret && answers.answer(to: c.id) { restored(c.text) != nil } }

    var current: Clip? { shown.first { $0.id == selected } ?? shown.first }

    // MARK: Beaky's voice

    func say(_ m: Mood, _ words: String) { mood = m; line = words }

    func greet() {
        if paused { return say(.sleep, "Paused. Still cozy.") }
        if misplaced { return say(.carry, "Almost there. Carry me home?") }
        if case .setup = screen, let setup {
            switch setup {
            case .history: return say(.perched, "Hello! A few quick things and I can start.")
            case .paste: return say(.curious, historyAsked ? "May I press the keys for you?" : "Hello! May I press the keys for you?")
            case .tryIt: return say(.carry, "Let me show you.")
            }
        }
        let hello = Greeting(for: history.clips)
        say(hello.guarding ? .guarding : .perched, hello.words)
    }

    // MARK: Housekeeping

    func everySecond(at time: Date = Date()) {
        if window() != .closed { now = time; lookWhereItGoes() }
        checkPaste()
        watchTray(at: time)
        waysBack.drop(time)
        let secretsBefore = history.clips.filter { $0.kind == .secret }.count
        if secretsBefore > 0 {
            forgetOld(at: time)
            if history.clips.filter({ $0.kind == .secret }).count < secretsBefore, case .list = screen { greet() }
        }
        wipeForgotten()
        guard Int(time.timeIntervalSince1970) % 60 == 0 else { return }
        if unsaved { saveNow() }
        if forgetOld(at: time) { changed() } // what is forgotten leaves the disk too
        // It waits for a warning, and for whatever else you are doing in Beaky.
        if eveningTidy, !paused, setup == nil, window() == .closed, case .list = screen, history.tidyIsDue(last: Date(timeIntervalSince1970: lastTidy), from: tidyFrom, now: time) {
            lastTidy = time.timeIntervalSince1970
            openTidy()
            showPanel?(true)
        }
    }

    /// Touches the history only when something is due, since each touch draws the window again.
    @discardableResult
    private func forgetOld(at time: Date) -> Bool {
        var kept = history
        kept.purge(now: time)
        guard kept.clips.count != history.clips.count else { return false }
        history = kept
        return true
    }

    func home() {
        screen = setup == nil && !misplaced ? .list : .setup
        greet()
        resumeEdit()
    }

    func openSettings() {
        screen = .settings
        agentProblem = nil
        lookForAgents()
        say(.perched, "Make yourself at home.")
    }

    func forgetEverything() {
        history.forget(Set(history.clips.filter { !$0.pinned }.map(\.id)))
        waysBack.clear() // you were told that there is no way back
        wipeForgotten()
        changed()
        home()
    }

    func changed() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            if !Task.isCancelled { self?.saveNow() }
        }
    }

    func saveNow() {
        guard safe == .open else { return }
        putAwayPictures()
        let failed = !vault.save(history) || !waitingPictures.isEmpty
        if failed != unsaved { unsaved = failed }
    }

    func trySaving() {
        saveNow()
        reply(unsaved ? .curious : .perched, unsaved ? "It still doesn’t work. Is there room on your Mac?" : "Saved. All cozy again.")
    }

    var opensAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set { try? newValue ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister(); objectWillChange.send() }
    }
}

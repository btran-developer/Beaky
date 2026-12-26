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

/// A one-time pointer to a feature, shown when it would help with what you just copied.
enum Tip: String { case compare, gather }

/// What has to happen before Beaky can do its job. Everything else is optional and lives in Settings.
enum SetupStep: Int { case history = 1, paste, tryIt }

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
    case settings
}

@MainActor
final class AppState: ObservableObject {
    @Published var history: History
    @Published var screen: Screen = .list
    @Published var query = ""
    @Published var filter: ClipFilter = .all
    @Published var selected: UUID?
    @Published var mood: Mood = .perched
    @Published var line = ""
    @Published var gathering: Gathering?
    /// Pasting from the stack has begun, so the open shortcut pastes the next item.
    @Published var stackLoaded = false
    /// Rows picked with ⌘-click or ⇧-click, in the order picked.
    @Published var picks: [UUID] = []
    @Published var tidyRows: [History.TidyRow] = []
    @Published var paused = false { didSet { if paused { say(.sleep, "Paused. Still cozy.") } else { greet() } } }
    @Published var canPaste = Paster.allowed
    /// Set when pasting starts working while Beaky is open, so the setup card can show it working.
    @Published var justAllowed = false
    /// Switched on in System Settings, but macOS only tells Beaky after it is reopened.
    @Published var needsReopen = false
    /// You went to switch it on, so Beaky offers to reopen. Kept between launches, so the next one can show that it works.
    @Published var sentToSettings = false
    /// You chose to press ⌘V yourself, so the list stops offering. Settings still does.
    @Published var pasteSkipped = UserDefaults.standard.bool(forKey: "pasteSkipped")
    /// Whether the last test paste landed. Nil before one, and while it runs.
    @Published var tryLanded: Bool?
    @Published var setup: SetupStep?
    @Published var safe: Safe = .locked
    @Published var tryText = ""
    @Published var tip: Tip?
    @AppStorage("tipsShown") var tipsShown = ""
    /// Screens whose first-time line was shown.
    @AppStorage("seen") var seen = ""
    /// Set while drawing pictures of the screens, so first-time lines show and your own settings stay as they are.
    var drawing = false
    @Published var manualPage = ManualPage.start
    var showManual: (() -> Void)?
    func openManual(_ page: ManualPage) { manualPage = page; showManual?() }
    /// Pasting worked on this Mac before. If it stops, macOS most likely forgot after a rebuild.
    @AppStorage("pasteWasAllowed") var pasteWasAllowed = false
    @AppStorage("pasteAsked") var pasteAsked = false
    @Published var now = Date()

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
    /// Who is who, for answers that come back. In memory only.
    private var tables: [(table: StandInTable, sent: String, made: Date)] = []
    /// Answers you chose to keep with their stand-ins.
    private var keptStandIns: Set<String> = []

    @AppStorage("shortcut") var shortcut = Shortcut.controlCommandV { willSet { objectWillChange.send() } didSet { shortcutHeard = false; onShortcut?() } }
    /// Set when the shortcut reaches Beaky, so Settings can show that it works.
    @Published var shortcutHeard = false
    @Published var shortcutTaken = false
    var onShortcut: (() -> Void)?
    var stopListening: (() -> Void)?

    @AppStorage("quiet") var quiet = false { willSet { objectWillChange.send() } }
    @AppStorage("openAt") var openAt = OpenAt.pointer { willSet { objectWillChange.send() } }
    @AppStorage("eveningTidy") var eveningTidy = false { willSet { objectWillChange.send() } }
    @AppStorage("lastTidy") var lastTidy = 0.0
    @AppStorage("keepDays") var keepDays = 30 { didSet { objectWillChange.send(); history.keepFor = Double(keepDays) * 86_400; changed() } }

    let clipboard = Clipboard()
    let vault: Vault
    var showPanel: ((_ quietly: Bool) -> Void)?
    var hidePanel: (() -> Void)?
    /// A short note beside the pointer. It shows even in Quiet mode.
    var showToast: ((String) -> Void)?
    /// The same note with an Undo button.
    var showUndo: ((String, @escaping () -> Void) -> Void)?
    /// The same note with a Yes button.
    var showOffer: ((String, @escaping () -> Void) -> Void)?
    private var watcher = SwapWatcher()
    private var secretOnBoard: (id: UUID, change: Int)?
    var trusted: Set<String> = []
    private var saveTask: Task<Void, Never>?
    private var tick: Timer?

    init(vault: Vault = .standard()) {
        self.vault = vault
        history = History()
        history.keepFor = Double(UserDefaults.standard.object(forKey: "keepDays") as? Int ?? 30) * 86_400
        clipboard.onCopy = { [weak self] in self?.copied($0) }
        if canPaste { pasteWasAllowed = true }
        greet()
    }

    func start() {
        beginSetup()
        publishTray() // clears a tray left behind by a crash
        clipboard.start()
        tick = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.everySecond() }
        }
    }

    // MARK: Setup

    private static let setupDone = 4

    private func beginSetup() {
        let saved = UserDefaults.standard
        let at = saved.object(forKey: "setupAt") as? Int ?? SetupStep.history.rawValue
        sentToSettings = saved.bool(forKey: "sentToSettings")
        if canPaste, sentToSettings { sent(false); justAllowed = at == Self.setupDone }
        if at != SetupStep.history.rawValue { openHistory() }
        if let step = SetupStep(rawValue: at) { go(to: step) }
    }

    private func go(to step: SetupStep?) {
        // Nothing to ask for when macOS already allows it.
        let next = step == .paste && canPaste ? .tryIt : step
        setup = next
        UserDefaults.standard.set(next?.rawValue ?? Self.setupDone, forKey: "setupAt")
        tryLanded = nil; tryText = ""
        home()
    }

    func afterHistory() { go(to: .paste) }

    func skipPasting() {
        pasteSkipped = true
        UserDefaults.standard.set(true, forKey: "pasteSkipped")
        pasteWasAllowed = false
        sent(false)
        finishSetup()
    }

    func finishSetup() { justAllowed = false; go(to: nil) }

    private func sent(_ on: Bool) {
        sentToSettings = on
        UserDefaults.standard.set(on, forKey: "sentToSettings")
    }

    /// Asks the Keychain for the key away from the main thread, since macOS may wait for your answer first.
    /// Copies made in the meantime are kept.
    func openHistory() {
        guard safe != .opening, safe != .open else { return }
        safe = .opening
        Task { [weak self] in
            let key = await Task.detached { Keychain.key() }.value
            guard let self else { return }
            guard let key else { safe = .refused; waitingPictures = []; return }
            vault.unlock(with: key)
            var opened = History(clips: vault.load())
            opened.keepFor = history.keepFor
            for c in history.clips.reversed() { opened.add(c) }
            opened.purge()
            history = opened
            habits = vault.loadHabits()
            safe = .open
            // Pictures need the key before they can be put away.
            let waiting = waitingPictures
            waitingPictures = []
            for p in waiting { keepPicture(p.png, source: p.source, at: p.at) }
            changed()
            if setup == .history { afterHistory() } else if case .list = screen { greet() }
        }
    }

    /// Copies that hold the words typed. When none does, the closest to a description.
    var shown: [Clip] {
        let exact = history.find(query, in: filter)
        return exact.isEmpty && !query.isEmpty ? guesses : exact
    }

    var guessing: Bool { !query.isEmpty && history.find(query, in: filter).isEmpty && !guesses.isEmpty }

    private var guesses: [Clip] {
        if let g = lastGuess, g.query == query, g.filter == filter, g.clips == history.clips.count, g.newest == history.clips.first?.id { return g.found }
        let clips = history.find("", in: filter)
        let found = Ask(query, apps: Array(Set(history.clips.compactMap(\.source)))).best(in: clips, near: OnDevice.near)
        lastGuess = (query, filter, history.clips.count, history.clips.first?.id, found)
        return found
    }
    /// The window asks for the list many times, so the last answer is kept.
    private var lastGuess: (query: String, filter: ClipFilter, clips: Int, newest: UUID?, found: [Clip])?
    var current: Clip? { shown.first { $0.id == selected } ?? shown.first }

    // MARK: Beaky's voice

    func say(_ m: Mood, _ words: String) { mood = m; line = words }

    func greet() {
        guard !paused else { return }
        if case .setup = screen, let setup {
            switch setup {
            case .history: return say(.perched, "Hello! Two quick things and I can start.")
            case .paste: return say(.curious, "May I press the keys for you?")
            case .tryIt: return say(.carry, "Let me show you.")
            }
        }
        let today = history.clips.filter { Calendar.current.isDateInToday($0.copiedAt) }.count
        let secrets = history.clips.filter { $0.kind == .secret }.count
        let number = NumberFormatter.localizedString(from: today as NSNumber, number: today < 100 ? .spellOut : .decimal)
        let count = number.prefix(1).uppercased() + number.dropFirst()
        say(secrets > 0 ? .guarding : .perched,
            history.clips.isEmpty ? "Nothing yet. Copy something."
                : today == 0 ? "New day. Your copies are here."
                : "\(count) \(today == 1 ? "thing" : "things") today."
                    + (secrets == 1 ? " One is a secret." : secrets > 1 ? " Some are secrets." : ""))
    }

    // MARK: Copying

    func copied(_ copy: Copy) {
        guard !paused else { return }
        if let png = copy.png { return addPicture(png, from: copy) }
        guard let text = copy.text, text.utf8.count < 2_000_000 else { return }

        if let alarm = watcher.observe(text, inputCount: copy.inputCount, fromOtherDevice: copy.fromOtherDevice) {
            screen = .swap(alarm)
            say(.alarm, "That is not what you copied.")
            showPanel?(true)
            return // the swapped one is not remembered
        }

        if putBack(text, from: copy) { return }

        if let label = SecretDetector.label(for: text) {
            let c = history.add(Clip(kind: .secret, text: text, source: copy.source, secretLabel: label))
            secretOnBoard = (c.id, clipboard.changeCount)
            if case .list = screen { say(.guarding, "Nobody gets past me.") }
            return
        }

        let clip = history.add(Clip(kind: Classifier.kind(of: text), text: text, rtf: copy.rtf, source: copy.source))
        if gathering?.add(clip) == true { say(.carry, "Got it. \(gathering!.items.count) so far.") }
        changed()
        offerTip(after: clip)
        warnIfRisky(text, from: copy)
    }

    private func warnIfRisky(_ text: String, from copy: Copy) {
        if !Self.writesCommands.contains(copy.sourceID ?? ""), !trusted.contains(text), let risk = PasteGuard.check(text) {
            screen = .careful(text, risk, source: copy.source)
            say(.alarm, "Wait. Read it again.")
            showPanel?(true)
        }
    }

    /// Where people write their own commands, so a warning would only nag.
    static let writesCommands: Set<String> = [
        "com.apple.Terminal", "com.googlecode.iterm2", "dev.warp.Warp-Stable", "com.mitchellh.ghostty", "net.kovidgoyal.kitty",
        "com.microsoft.VSCode", "com.apple.dt.Xcode", "dev.zed.Zed", "com.todesktop.230313mzl4w4u92",
    ]

    private var waitingPictures: [(png: Data, source: String?, at: Date)] = []

    private func addPicture(_ png: Data, from copy: Copy) { addPicture(png, source: copy.source) }

    private func addPicture(_ png: Data, source: String?) {
        // Before the Keychain answers, hold a few in memory.
        if safe == .locked || safe == .opening {
            waitingPictures = Array((waitingPictures + [(png, source, Date())]).suffix(10))
            return
        }
        keepPicture(png, source: source, at: Date())
    }

    private func keepPicture(_ png: Data, source: String?, at: Date) {
        guard let file = vault.savePicture(png) else { return }
        let clip = history.add(Clip(kind: .image, text: "", imageFile: file, source: source, copiedAt: at))
        changed()
        Task {
            let words = await OnDevice.words(inPicture: png)
            history.setWords(clip.id, words)
            changed()
        }
    }

    /// A picture dragged onto Beaky. You put it there on purpose, so it counts even while paused.
    func dropped(_ png: Data) {
        guard safe != .refused else { showToast?("I can’t keep pictures without the Keychain."); return }
        addPicture(png, source: nil)
        say(.carry, "Got it. I will read the words in it.")
        showToast?("Beaky has your picture.")
    }

    // MARK: Pasting

    /// Answers from an AI get the real details back.
    func restored(_ text: String) -> String? { restoring(text)?.text }

    /// Everyday text can say "Order 1" too, so copies are only changed by themselves for this long after "Copy for AI".
    private static let putBackFor: TimeInterval = 3_600

    private func restoring(_ text: String, since: Date = .distantPast) -> (text: String, put: [StandIn])? {
        guard !keptStandIns.contains(text),
              let t = tables.last(where: { $0.made > since && $0.sent != text && $0.table.appears(in: text) }) else { return nil }
        return (t.table.restore(text), t.table.found(in: text))
    }

    /// When you copy an answer that uses stand-ins, the real details go straight onto the clipboard,
    /// so ⌘V in any app pastes them. Undo keeps the stand-ins instead.
    private func putBack(_ answer: String, from copy: Copy) -> Bool {
        guard let found = restoring(answer, since: Date() - Self.putBackFor) else { return false }
        let (real, put) = (found.text, found.put)
        let label = SecretDetector.label(for: real)
        let change = clipboard.write(text: real, secret: label != nil)
        watcher.accept(real, inputCount: Clipboard.inputCount())
        let clip: Clip
        if let label {
            // A key put back into an answer is still a key: it stays in memory and forgets itself.
            clip = history.add(Clip(kind: .secret, text: real, source: copy.source, secretLabel: label))
            secretOnBoard = (clip.id, change)
        } else {
            clip = history.add(Clip(kind: Classifier.kind(of: real), text: real, source: copy.source))
        }
        changed()
        let names = put.prefix(2).map(StandInTable.label).joined(separator: put.count == 2 ? " and " : ", ")
        let words = "Put back " + (put.count > 2 ? "\(names) and \(put.count - 2) more" : names) + "."
        say(.perched, words)
        showUndo?(words) { [weak self] in self?.keepStandIns(answer, instead: clip.id, change: change) }
        // An AI's answer can hold a risky command like any other copy.
        warnIfRisky(real, from: copy)
        return true
    }

    private func keepStandIns(_ answer: String, instead id: UUID, change: Int) {
        keptStandIns.insert(answer)
        history.forget([id])
        history.add(Clip(kind: Classifier.kind(of: answer), text: answer))
        if clipboard.changeCount == change { clipboard.write(text: answer); watcher.accept(answer, inputCount: Clipboard.inputCount()) }
        if secretOnBoard?.id == id { secretOnBoard = nil }
        changed()
        say(.perched, "Stand-ins kept.")
    }

    /// Where a copy is about to go. Nil when either end is unknown.
    private func route(_ c: Clip) -> Route? {
        guard let from = c.source, let app = NSWorkspace.shared.frontmostApplication, app != .current, let to = app.localizedName else { return nil }
        return Route(from: from, to: to, kind: c.kind)
    }

    private func learn(_ c: Clip, cleaned: Bool) {
        guard let route = route(c) else { return }
        if let offer = habits.saw(route, cleaned: cleaned) {
            habitOffer = offer
            // The window closes to paste, so ask beside the pointer. The question also waits in the list.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.showOffer?("Cleaned \(Habits.enough) in a row from \(route.from) into \(route.to). Always do that?") { self?.answerHabit(true) }
            }
        }
        vault.save(habits)
    }

    func answerHabit(_ yes: Bool) {
        guard let h = habitOffer else { return }
        yes ? habits.accept(h) : habits.decline(h)
        habitOffer = nil
        vault.save(habits)
        say(yes ? .pebble : .perched, yes ? "I will do it from now on." : "Fine. I won’t ask again.")
    }

    func forgetHabit(_ h: Habit) { habits.forget(h); vault.save(habits) }

    /// `asCopied` skips a learned habit for this one paste.
    func paste(_ clip: Clip? = nil, asCopied: Bool = false) {
        guard let c = clip ?? current else { return say(.curious, "Pick something first and I will fetch it.") }
        if c.kind == .secret { return pasteSecret(c) }
        if c.kind == .image {
            guard let png = c.imageFile.flatMap(vault.picture) else { return say(.curious, "I can't open that picture any more.") }
            clipboard.write(png: png)
        } else {
            let real = restored(c.text), text = real ?? c.text
            if let risk = PasteGuard.check(text), !trusted.contains(text) {
                screen = .careful(text, risk, source: c.source)
                return say(.alarm, "Wait. Read it again.")
            }
            if real == nil {
                let cleaned = CleanPaste.clean(text)
                if !asCopied, let r = route(c), habits.does(r) {
                    clipboard.write(text: cleaned.text)
                    history.pasted(c.id)
                    changed()
                    return deliver("Cleaned first, as you like it.")
                }
                // Leaving a copy alone only says something when there was something to clean.
                if c.rtf != nil || !cleaned.changes.isEmpty { learn(c, cleaned: false) }
            }
            clipboard.write(text: text, rtf: real == nil ? c.rtf : nil)
        }
        history.pasted(c.id)
        changed()
        deliver("Delivered.")
    }

    func paste(plain text: String, from clip: Clip? = nil, saying words: String = "Delivered.") {
        clipboard.write(text: text)
        // Only a clean paste comes with its clip.
        if let clip { history.pasted(clip.id); changed(); learn(clip, cleaned: true) }
        deliver(words)
    }

    /// The button's word. Without permission to press ⌘V, Beaky can only copy.
    var pasteWord: String { canPaste ? "Paste" : "Copy" }

    private func pasteSecret(_ c: Clip) {
        let change = clipboard.write(text: c.text, secret: true)
        history.pasted(c.id) // a secret is forgotten as soon as it leaves
        secretOnBoard = nil
        if canPasteNow() {
            deliver("Pasted, then forgotten.") { [weak self, clipboard] in
                clipboard.clear(ifStill: change)
                self?.showToast?("Pasted, then wiped from the clipboard.")
            }
        } else {
            deliver("", toast: "Copied. Press ⌘V within 10 seconds.")
            DispatchQueue.main.asyncAfter(deadline: .now() + 10) { [clipboard] in clipboard.clear(ifStill: change) }
        }
    }

    func checkPaste() {
        let now = Paster.allowed
        if now, !canPaste { justAllowed = true }
        if now, !pasteWasAllowed { pasteWasAllowed = true }
        if now != canPaste { canPaste = now }
        if now, pasteSkipped { pasteSkipped = false; UserDefaults.standard.set(false, forKey: "pasteSkipped") }
        if now, setup == .paste { go(to: .tryIt) }
        let reopen = !now && Paster.needsReopen
        if reopen != needsReopen {
            needsReopen = reopen
            // System Settings is in front by now, so bring the last step back into view.
            if reopen, setup == .paste { showPanel?(true) }
        }
    }

    private func canPasteNow() -> Bool { checkPaste(); return canPaste }

    /// Asks macOS the first time, which adds Beaky to the Accessibility list. After that, opens the list.
    func allowPasting() {
        sent(true)
        if pasteAsked { Paster.openSettings() } else { pasteAsked = true; Paster.ask() }
    }

    /// Opens a fresh copy of Beaky and quits this one.
    func reopen() {
        saveNow()
        sent(true)
        stopListening?() // so the new copy finds the shortcut free
        let how = NSWorkspace.OpenConfiguration()
        how.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: Bundle.main.bundleURL, configuration: how) { [weak self] app, _ in
            let opened = app != nil
            Task { @MainActor in
                if opened { return NSApp.terminate(nil) }
                self?.onShortcut?()
                self?.say(.curious, "I could not reopen myself. Please quit me and open me again.")
            }
        }
    }

    /// Proves pasting works by pasting a line into the setup card, then puts your clipboard back as it was.
    func tryPaste() {
        let saved = clipboard.snapshot()
        clipboard.write(text: "Beaky pasted this.")
        tryText = ""
        tryLanded = nil
        // A moment for the box to take the keyboard first.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self, clipboard] in
            Paster.pressPasteWhenKeysUp { [weak self] in
                clipboard.restore(saved)
                guard let self else { return }
                tryLanded = tryText.contains("Beaky pasted this.")
                if setup != nil { say(tryLanded == true ? .carry : .curious, tryLanded == true ? "Delivered. We are ready." : "Hmm. That did not land.") }
            }
        }
    }

    /// Hands the clipboard over: presses ⌘V once your fingers are off the keys, or says plainly that it only copied.
    private func deliver(_ words: String, toast: String = "Copied. Press ⌘V to paste.", then done: (() -> Void)? = nil) {
        if let t = clipboard.board.string(forType: .string) { watcher.accept(t, inputCount: Clipboard.inputCount()) }
        screen = .list
        hidePanel?()
        guard canPasteNow() else {
            say(.perched, "It is on your clipboard. Press ⌘V to paste.")
            showToast?(toast)
            return
        }
        say(.perched, words)
        Paster.pressPasteWhenKeysUp(then: done)
    }

    func clean(_ clip: Clip? = nil) {
        guard let c = clip ?? current else { return say(.curious, "Pick something first and I will fetch it.") }
        guard c.kind != .secret, c.kind != .image else { return paste(c) }
        if PasteGuard.check(c.text) != nil, !trusted.contains(c.text) { return paste(c) }
        let text = restored(c.text) ?? c.text
        let result = CleanPaste.clean(text)
        if result.changes.isEmpty { return paste(plain: result.text, from: c, saying: "Delivered. Left the odd fonts behind.") }
        screen = .clean(c, result)
        say(.curious, "This had bits stuck to it.")
    }

    func togglePin(_ clip: Clip? = nil) {
        guard let c = clip ?? current else { return }
        guard history.setPinned(c.id, !c.pinned) else { return say(.guarding, "Not that one. Secrets never go in the nest.") }
        say(c.pinned ? .perched : .pebble, c.pinned ? "Out of the nest." : "In the nest. It stays until you say so.")
        changed()
    }

    func forget(_ clip: Clip) {
        if clip.kind == .secret, let s = secretOnBoard, s.id == clip.id { clipboard.clear(ifStill: s.change); secretOnBoard = nil }
        let picture = clip.imageFile.flatMap(vault.picture)
        history.forget([clip.id])
        say(.perched, "Forgotten.")
        changed()
        guard clip.kind != .secret else { return }
        showUndo?("Forgotten.") { [weak self] in
            // The picture's file goes with the copy, so it is written again.
            guard let self, clip.imageFile == nil || picture.flatMap(vault.savePicture) != nil else { return }
            history.restore(clip)
            changed()
            say(.perched, "Back where it was.")
        }
    }

    func notSecret(_ clip: Clip) {
        history.notSecret(clip.id)
        if secretOnBoard?.id == clip.id { secretOnBoard = nil }
        say(.perched, "Fair enough. I will remember it.")
        changed()
    }

    func home() { screen = setup == nil ? .list : .setup; greet() }

    // MARK: Tips

    private func offerTip(after clip: Clip) {
        guard gathering == nil else { return }
        tip = nil
        if !tipsShown.contains(Tip.compare.rawValue),
           let before = history.clips.dropFirst().first(where: { $0.kind != .secret && $0.kind != .image }),
           Suggest.alike(before.text, clip.text) { tip = .compare; return }
        // Three short copies in a minute, none pasted yet, look like a form being filled in.
        let quick = Array(history.clips.prefix(3))
        if !tipsShown.contains(Tip.gather.rawValue), quick.count == 3,
           quick.allSatisfy({ ($0.kind == .text || $0.kind == .link) && $0.pasteCount == 0 && $0.text.count < 200 }),
           clip.copiedAt.timeIntervalSince(quick[2].copiedAt) < 60 { tip = .gather }
    }

    func useTip() {
        guard let t = tip else { return }
        dismissTip()
        switch t {
        case .compare: compareLastTwo()
        case .gather: picks = history.clips.prefix(3).reversed().map(\.id)
        }
    }

    func dismissTip() {
        if let t = tip { tipsShown += t.rawValue + "," }
        tip = nil
    }

    // MARK: Warnings

    func clearRisky(_ text: String) {
        if clipboard.board.string(forType: .string) == text { clipboard.clear(ifStill: clipboard.changeCount) }
        history.forget(Set(history.clips.filter { $0.text == text }.map(\.id)))
        changed()
        home()
        say(.perched, "Gone. Good call.")
    }

    func trust(_ text: String) { trusted.insert(text); home() }

    func putMineBack(_ alarm: SwapAlarm) {
        clipboard.write(text: alarm.original)
        watcher.accept(alarm.original, inputCount: Clipboard.inputCount())
        home()
        say(.guarding, "Yours is back. Check it once more when you paste.")
    }

    func keepNew(_ alarm: SwapAlarm) {
        watcher.accept(alarm.replacement, inputCount: Clipboard.inputCount())
        history.add(Clip(kind: .text, text: alarm.replacement))
        changed()
        home()
    }

    // MARK: Compare, gather, tidy

    func compareLastTwo() {
        let texts = history.clips.filter { $0.kind != .secret && $0.kind != .image }.prefix(2)
        guard texts.count == 2 else { screen = .list; return say(.curious, "I need two copies to compare.") }
        let (new, old) = (texts[0], texts[1])
        let c = Comparison(old.text, new.text)
        screen = .compare(c, old, new)
        say(.curious, c.changeCount == 0 ? "No difference at all." : c.changeCount == 1 ? "One change." : "\(c.changeCount) changes.")
    }

    func startGathering() {
        gathering = Gathering()
        stackLoaded = false
        screen = .gather
        say(.carry, "Copy away. I will carry them.")
    }

    func endGathering() {
        gathering = nil
        stackLoaded = false
        home()
    }

    var pickedClips: [Clip] { picks.compactMap { id in history.clips.first { $0.id == id } } }

    /// ⌘-click adds or removes a row. ⇧-click picks every row from the selected one to this one.
    func pick(_ clip: Clip, range: Bool) {
        if range, let from = shown.firstIndex(where: { $0.id == (picks.last ?? current?.id) }),
           let to = shown.firstIndex(where: { $0.id == clip.id }) {
            let ids = (from <= to ? Array(shown[from...to]) : Array(shown[to...from].reversed())).map(\.id)
            picks = picks.filter { !ids.contains($0) } + ids
        } else if let i = picks.firstIndex(of: clip.id) {
            picks.remove(at: i)
        } else {
            if picks.isEmpty, let c = current, c.id != clip.id { picks = [c.id] }
            picks.append(clip.id)
        }
        selected = clip.id
    }

    /// The picked rows become a stack: the first pastes now, and the shortcut pastes each next one.
    func pastePickedInOrder() {
        gathering = Gathering(items: pickedClips)
        picks = []
        stackLoaded = true
        pasteNextGathered()
    }

    func pastePicked(asRow: Bool) {
        let g = Gathering(items: pickedClips)
        picks = []
        paste(plain: asRow ? g.asRow : g.asList)
    }

    func pasteNextGathered() {
        guard var g = gathering, let c = g.advance() else { return say(.carry, "That was the last one.") }
        gathering = g
        stackLoaded = true
        clipboard.write(text: c.text)
        history.pasted(c.id)
        let left = g.items.count - g.next
        deliver(left == 0 ? "That was the last one." : "\(left) to go.")
        screen = .gather
        // The stack ends by itself once everything is pasted.
        if left == 0 {
            if canPaste { showToast?("That was the last one.") }
            gathering = nil
            stackLoaded = false
            screen = .list
        }
    }

    func openTidy() {
        tidyRows = history.tidyRows(since: Calendar.current.startOfDay(for: Date()))
        screen = .tidy
        say(.pebble, tidyRows.isEmpty ? "Nothing to tidy." : "Worth a pebble?")
    }

    func finishTidy(keepAll: Bool = false) {
        if !keepAll { history.tidy(tidyRows); changed() }
        lastTidy = Date().timeIntervalSince1970
        home()
        say(.sleep, "All tidy.")
    }

    // MARK: Stand-ins

    func openStandIns(_ clip: Clip? = nil) {
        guard let c = clip ?? current, c.kind != .secret, c.kind != .image else { return say(.guarding, "Not that one.") }
        alsoHide = []; leaveAlone = []
        screen = .standIns(c)
        redoStandIns(c)
        say(.perched, "The AI gets the story, not the names.")
    }

    func redoStandIns(_ c: Clip) {
        (aiText, aiTable) = StandInTable.hide(in: c.text, names: OnDevice.names(in: c.text), others: alsoHide, except: leaveAlone)
    }

    func copyForAI() {
        clipboard.write(text: aiText)
        tables = (tables + [(aiTable, aiText, Date())]).suffix(5)
        home()
        say(.perched, "Ready. Copy the answer and the real details come back.")
    }

    // MARK: Housekeeping

    private func everySecond() {
        now = Date()
        checkPaste()
        watchTray()
        let secretsBefore = history.clips.filter { $0.kind == .secret }.count
        if secretsBefore > 0 {
            history.purge(now: now)
            if let s = secretOnBoard, !history.clips.contains(where: { $0.id == s.id }) {
                clipboard.clear(ifStill: s.change)
                secretOnBoard = nil
            }
            if history.clips.filter({ $0.kind == .secret }).count < secretsBefore, case .list = screen { greet() }
        }
        guard Int(now.timeIntervalSince1970) % 60 == 0 else { return }
        history.purge(now: now)
        let c = Calendar.current
        if eveningTidy, !paused, setup == nil, c.component(.hour, from: now) >= 18,
           !c.isDate(Date(timeIntervalSince1970: lastTidy), inSameDayAs: now),
           history.tidyRows(since: c.startOfDay(for: now)).count >= 5 {
            lastTidy = now.timeIntervalSince1970
            openTidy()
            showPanel?(true)
        }
    }

    func forgetEverything() {
        history.forget(Set(history.clips.filter { !$0.pinned }.map(\.id)))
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

    func saveNow() { vault.save(history) }

    var opensAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set { try? newValue ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister(); objectWillChange.send() }
    }
}

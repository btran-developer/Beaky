import AppKit
import CryptoKit
import BeakyCore

/// A made-up Mac: its own clipboards, folder and key, with a person who only copies and pastes what a flow says.
@MainActor
final class World {
    let board = NSPasteboard(name: .init("beaky-flow-\(UUID())"))
    let tray = NSPasteboard(name: .init("beaky-flow-tray-\(UUID())")), trayBack = NSPasteboard(name: .init("beaky-flow-back-\(UUID())"))
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent("beaky-flow-\(UUID())")
    let key = SymmetricKey(size: .bits256)

    var front: (name: String?, id: String?)? = ("Notes", "com.apple.Notes")
    var open: [IgnoredApp] = []
    var inputs: UInt64 = 1
    var allowed: Bool, reopen = false, keyIsNew = false, misplaced = false
    var idle = 0.0, version = OperatingSystemVersion(majorVersion: 26, minorVersion: 0, patchVersion: 0)
    /// What happened, in order.
    private(set) var pasted: [String?] = [], toasts: [String] = [], bubbles: [Message] = [], notes: [Note] = [], shows: [Bool] = [], hides = 0, asked: [String] = [], waits: [Double] = []
    var undo: (() -> Void)?, offer: (() -> Void)?
    var window = BeakyWindow.closed
    /// How often Beaky asked whether the AI in macOS is ready.
    private(set) var askedForAI = 0
    var onPaste: ((String?) -> Void)?
    private var later: [() -> Void] = []

    /// Kept until the next flow, because Beaky's side only holds them loosely.
    static var all: [World] = []

    init(allowed: Bool = true) {
        self.allowed = allowed
        Self.all.append(self)
    }

    deinit {
        for b in [board, tray, trayBack] { b.releaseGlobally() }
        try? FileManager.default.removeItem(at: folder)
    }

    /// Opens Beaky. Doing it again is a second launch with the same files and settings.
    func launch() -> AppState {
        var mac = Mac()
        (mac.board, mac.tray, mac.trayBack) = (board, tray, trayBack)
        mac.frontApp = { [unowned self] in front }
        mac.inputCount = { [unowned self] in inputs }
        mac.idle = { [unowned self] in idle }
        mac.openApps = { [unowned self] in open }
        mac.version = version
        mac.misplaced = { [unowned self] in misplaced }
        mac.keyIsNew = { [unowned self] in keyIsNew }
        mac.mayPaste = { [unowned self] in allowed }
        mac.needsReopen = { [unowned self] in reopen }
        mac.askToPaste = { [unowned self] in asked.append("macOS") }
        mac.openPasteSettings = { [unowned self] in asked.append("Settings") }
        mac.pressPaste = { [unowned self] done in
            pasted.append(onBoard)
            onPaste?(onBoard)
            done?()
        }
        let home = folder.appendingPathComponent("home").path
        mac.skill = { AgentSkill(home: home, command: $0) }
        let key = key
        mac.key = { key }
        mac.after = { [unowned self] seconds, work in waits.append(seconds); later.append(work) }
        mac.canReshape = { [unowned self] in askedForAI += 1; return true }
        mac.names = { $0.contains("Dana Okafor") ? ["Dana Okafor"] : [] }
        mac.near = { _ in [] }
        mac.words = { _ in "" }
        let s = AppState(vault: Vault(folder: folder, key: nil), mac: mac)
        s.showToast = { [unowned self] in toasts.append($0) }
        s.showBubble = { [unowned self] in
            bubbles.append($0)
            if $0.button == "Undo" { undo = $1 } else if $0.button != nil { offer = $1 }
        }
        s.showUndo = { [unowned self] in undo = $1 }
        s.showNote = { [unowned self] in
            toasts.append($0.words)
            notes.append($0)
            if $0.button == "Undo" { undo = $0.act } else if $0.button != nil { offer = $0.act }
        }
        s.showPanel = { [unowned self] in shows.append($0); window = $0 ? .open : .inUse }
        s.window = { [unowned self] in window }
        s.hidePanel = { [unowned self] in hides += 1; window = .closed }
        look = { [weak s] in s?.clipboard.look() }
        return s
    }
    private var look: () -> Void = {}

    var onBoard: String? { board.string(forType: .string) }
    var types: Set<String> { Set((board.types ?? []).map(\.rawValue)) }
    /// What Beaky wrote in this person's home folder.
    var homeFiles: [URL] {
        let all = FileManager.default.enumerator(at: folder.appendingPathComponent("home"), includingPropertiesForKeys: [.isRegularFileKey])?.compactMap { $0 as? URL } ?? []
        return all.filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]))?.isRegularFile == true }
    }
    var files: [String] { (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] }

    /// `byHand` is false when a program changes the clipboard and nobody touched a key.
    func copy(_ text: String? = nil, rtf: Data? = nil, png: Data? = nil, from app: String, id: String? = nil, mark: String? = nil, byHand: Bool = true) {
        let before = front
        front = (app, id)
        if byHand { inputs += 2 }
        board.clearContents()
        let item = NSPasteboardItem()
        if let text { item.setString(text, forType: .string) }
        if let rtf { item.setData(rtf, forType: .rtf) }
        if let png { item.setData(png, forType: .png) }
        if let mark { item.setData(Data(), forType: .init(mark)) }
        board.writeObjects([item])
        look()
        front = before
    }

    /// Lets the waiting time pass for everything that asked to run later.
    func runLater() {
        let now = later
        later = []
        now.forEach { $0() }
    }
}

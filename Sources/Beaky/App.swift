import AppKit
import Carbon.HIToolbox
import Combine
import SwiftUI
import BeakyCore

/// Floats over other apps without taking you out of the one you are in.
final class FloatingPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let state: AppState
    /// Set by `--droptest`: only the window and its dropping, without your history or shortcut.
    private let testing: Bool
    var onDropTested: (() -> Void)?
    private(set) var panel: FloatingPanel!
    private var status: NSStatusItem!
    private var openKey: HotKey?
    private var watching: Set<AnyCancellable> = []
    private var toast: NSPanel?
    private let bubble = BubblePanel()
    private let drop = PictureDrop()
    private var pill: NSPanel?
    private var toastCount = 0
    private var notes = NoteLine()
    /// Opened with the shortcut and its keys are still down. Tapping its letter again steps down the list,
    /// and letting go pastes, the way ⌘Tab switches apps.
    private var holding = false, stepped = false
    /// A warning stays up until it is answered.
    private var warning: Bool {
        switch state.screen { case .swap, .careful: true; default: false }
    }

    init(state: AppState? = nil) {
        self.state = state ?? AppState()
        testing = state != nil
    }

    func applicationDidFinishLaunching(_ note: Notification) {
        let view = NSHostingController(rootView: RootView().environmentObject(state))
        view.sizingOptions = .preferredContentSize
        panel = FloatingPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        panel.contentViewController = view
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.appearance = NSAppearance(named: .aqua)
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.isMovableByWindowBackground = true
        panel.delegate = self
        view.view.wantsLayer = true
        view.view.layer?.cornerRadius = 20
        view.view.layer?.masksToBounds = true

        status = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        status.button?.target = self
        status.button?.action = #selector(clicked)
        status.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        status.button?.setAccessibilityLabel("Beaky")
        state.$mood.removeDuplicates().sink { [weak self] in self?.status.button?.image = Art.menuBar($0) }.store(in: &watching)

        state.window = { [weak self] in self?.panel.isVisible != true ? .closed : self?.panel.isKeyWindow == true ? .inUse : .open }
        state.showPanel = { [weak self] in self?.show(quietly: $0) }
        state.hidePanel = { [weak self] in self?.panel.orderOut(nil); self?.updatePill() }
        state.showToast = { [weak self] in self?.show(Note($0)) }
        state.showBubble = { [weak self] in self?.bubble.show($0, act: $1) }
        bubble.icon = { [weak self] in self?.iconFrame }
        bubble.display = { [state] in Placement.display(typingIn: state.mac.typingIn(), pointer: NSEvent.mouseLocation, of: Mac.displays()) }
        state.showUndo = { [weak self] in self?.show(Note($0, button: "Undo", act: $1)) }
        state.stopListening = { [weak self] in self?.openKey?.remove() }
        state.onShortcut = { [weak self] in self?.listen() }
        state.showManual = { [weak self] in self?.openManual() }
        state.showNote = { [weak self] in self?.show($0) }
        if !testing { listen() }
        // The new value lands after this runs.
        state.$gathering.map { $0 != nil }.removeDuplicates().sink { [weak self] _ in DispatchQueue.main.async { self?.updatePill() } }.store(in: &watching)
        state.$gathering.combineLatest(state.$canPaste).map { AppState.takesCommandV($0, canPaste: $1) }.removeDuplicates().sink { [weak self] on in
            self?.state.mac.takeCommandV(on ? { self?.commandV() } : nil)
        }.store(in: &watching)
        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] e in
            guard let self else { return e }
            if e.type == .flagsChanged { self.letGo(e); return e }
            return self.key(e) ? nil : e
        }

        drop.onPicture = { [weak self] in self?.state.dropped($0); self?.onDropTested?() }
        drop.onNothing = { [weak self] in self?.state.reply(.curious, "I could not read that picture.", outside: "I could not read that picture.") }
        drop.attach(to: panel)
        if let icon = status.button?.window { drop.attach(to: icon); icon.delegate = drop }

        if testing { return }
        state.start()
        if !state.misplaced { state.updater = Updates(state: state) { [weak self] in self?.panel.isVisible ?? true } }
        // After an update by itself, Beaky comes back without opening its window.
        if Updates.cameBackByItself() { return }
        // macOS places the menu bar icon a moment after launch.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.show(quietly: false) }
    }

    func applicationWillTerminate(_ note: Notification) {
        state.quitting()
    }

    // The window passes on what is dragged over it.
    @objc func draggingEntered(_ info: NSDraggingInfo) -> NSDragOperation { drop.draggingEntered(info) }
    @objc func draggingUpdated(_ info: NSDraggingInfo) -> NSDragOperation { drop.draggingUpdated(info) }
    @objc func prepareForDragOperation(_ info: NSDraggingInfo) -> Bool { true }
    @objc func performDragOperation(_ info: NSDraggingInfo) -> Bool {
        guard drop.performDragOperation(info) else { return false }
        // Stay open to show it, and close like any other time.
        stopWatchingDrag()
        panel.makeKeyAndOrderFront(nil)
        return true
    }

    /// Command V while a list is being pasted. In a text box of Beaky's own it means what it always does.
    private func commandV() {
        if case .gather = state.screen, panel.isKeyWindow { return state.pasteNextGathered() }
        if NSApp.keyWindow != nil { NSApp.sendAction(#selector(NSText.paste(_:)), to: nil, from: nil) } else { state.pasteNextGathered() }
    }

    /// Registers the chosen shortcut in place of the last one.
    private func listen() {
        openKey?.remove()
        guard !state.recording else { return }
        state.shortcutTaken = !state.shortcut.isFree
        openKey = HotKey(key: state.shortcut.key, modifiers: state.shortcut.modifiers) { [weak self] in
            guard let self else { return }
            state.shortcutHeard = true
            // In Settings, pressing it is a test, so the window stays. From another app you want your copies.
            if case .settings = state.screen, panel.isVisible {
                if panel.isKeyWindow { return }
                state.home()
            }
            if holding, panel.isVisible, panel.isKeyWindow, case .list = state.screen {
                stepped = true
                return state.move(1)
            }
            toggle()
            holding = panel.isVisible && NSEvent.modifierFlags.isSuperset(of: state.shortcut.flags)
            stepped = false
        }
    }

    // MARK: Window

    func toggle() { panel.isVisible && panel.isKeyWindow ? panel.orderOut(nil) : show(quietly: false) }

    /// Quietly means without taking the keyboard from what you are typing.
    private func show(quietly: Bool) {
        bubble.windowOpened()
        if !panel.isVisible { state.windowReopened() }
        if !quietly {
            stopWatchingDrag()
            state.checkPaste()
            state.query = ""; state.filter = .all; state.selected = nil; state.picks = []
            if state.gathering != nil, !warning { state.screen = .gather }
            if case .list = state.screen { state.home() }
        }
        place()
        quietly ? panel.orderFrontRegardless() : panel.makeKeyAndOrderFront(nil)
        updatePill()
    }

    private func place() {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        let width: CGFloat = 400
        var x: CGFloat, y: CGFloat
        // Setup sits at the side, so System Settings can be seen next to it.
        if state.openAt == .pointer, state.setup == nil {
            // The search box lands just under the pointer. Beaky and its line sit above it.
            x = mouse.x - 40
            y = mouse.y + (state.quiet ? 22 : 96)
        } else {
            // Under the icon when it is on this screen, and otherwise at the right, where menu bar icons live.
            let icon = status.button?.window?.frame ?? .zero
            let placed = icon.minX > area.minX && icon.maxX <= area.maxX && icon.minY >= area.maxY - 60
            x = placed ? icon.midX - width / 2 : area.maxX
            y = area.maxY - 6
        }
        x = min(max(x, area.minX + 8), area.maxX - width - 8)
        y = min(max(y, area.minY + max(panel.frame.height, 300) + 8), area.maxY - 6)
        top = y
        panel.setFrameTopLeftPoint(NSPoint(x: x, y: y))
    }

    /// Keep the top edge still when a screen is taller or shorter than the last.
    private var top: CGFloat?
    func windowDidMove(_ n: Notification) { top = panel.frame.maxY }
    func windowDidResize(_ n: Notification) {
        // A taller screen must not hang off the bottom of the display, so the top moves up if it has to.
        if let area = panel.screen?.visibleFrame, let t = top, t - panel.frame.height < area.minY + 8 {
            top = min(area.minY + 8 + panel.frame.height, area.maxY - 6)
        }
        if let top, abs(panel.frame.maxY - top) > 0.5 { panel.setFrameTopLeftPoint(NSPoint(x: panel.frame.minX, y: top)) }
        panel.invalidateShadow()
    }

    func windowDidResignKey(_ n: Notification) {
        holding = false
        state.stopRecording()
        guard !state.staysOpen else { return }
        watchDrag()
        // The button is still down, so this may be the start of a drag to Beaky. Close once it is let go.
        if !mouseDown { close() }
    }

    /// While gathering, a small pill stands in for the window, so it is not in your way while you copy.
    private func close() { state.closeWindow() }

    // MARK: Dragging a picture here

    private var dragTimer: Timer?
    private var dragging = false, dragCount = 0
    private var mouseDown: Bool { NSEvent.pressedMouseButtons & 1 != 0 }

    /// Clicking a picture in another app closes the window. For a minute after that, starting to drag one brings it back.
    private func watchDrag() {
        stopWatchingDrag()
        let until = Date() + 60
        dragCount = NSPasteboard(name: .drag).changeCount
        dragTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                if self.mouseDown {
                    let board = NSPasteboard(name: .drag)
                    guard !self.dragging, board.changeCount != self.dragCount else { return }
                    self.dragCount = board.changeCount
                    if PictureDrop.mayHold(board) { self.offerDrop() }
                    return
                }
                if self.dragging {
                    self.dragging = false
                    self.state.dropReady = false
                    // A drop lands a moment after the button is let go.
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                        guard let self, !panel.isKeyWindow, !dragging, !state.staysOpen else { return }
                        close()
                    }
                } else if self.panel.isVisible, !self.panel.isKeyWindow, !self.state.staysOpen, Date() < until {
                    self.close()
                }
                if Date() > until { self.stopWatchingDrag() }
            }
        }
    }

    private func stopWatchingDrag() {
        dragTimer?.invalidate()
        dragTimer = nil
        dragging = false
        state.dropReady = false
    }

    private func offerDrop() {
        dragging = true
        state.dropReady = true
        let mouse = NSEvent.mouseLocation
        // Step aside when the window would cover what you are dragging.
        if !panel.isVisible, panel.frame.insetBy(dx: -20, dy: -20).contains(mouse),
           let area = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame {
            let right = mouse.x + 90, width = panel.frame.width
            let x = right + width < area.maxX ? right : max(mouse.x - 90 - width, area.minX + 8)
            panel.setFrameOrigin(NSPoint(x: x, y: panel.frame.minY))
        }
        panel.orderFrontRegardless()
        updatePill()
    }

    // MARK: Manual

    /// Never takes the keyboard. So Beaky stays open while you click in it, and pastes still land in the app you were using.
    private final class ManualPanel: NSPanel { override var canBecomeKey: Bool { false } }
    private var manual: NSPanel?

    /// Opens beside Beaky's window when that is open, so you can read and try at the same time.
    private func openManual() {
        let window = manual ?? {
            let w = ManualPanel(contentRect: .zero, styleMask: [.titled, .closable, .nonactivatingPanel], backing: .buffered, defer: true)
            w.contentView = FirstClickHost(rootView: ManualView().environmentObject(state))
            w.hidesOnDeactivate = false
            w.title = "Beaky’s manual"
            w.appearance = NSAppearance(named: .aqua)
            w.isReleasedWhenClosed = false
            w.setContentSize(NSSize(width: 660, height: 480))
            w.center()
            manual = w
            return w
        }()
        guard panel.isVisible, let area = panel.screen?.visibleFrame else {
            return window.orderFrontRegardless()
        }
        let size = window.frame.size, room = panel.frame.minX - area.minX > size.width + 16
        let x = room ? panel.frame.minX - size.width - 12 : min(panel.frame.maxX + 12, area.maxX - size.width)
        window.setFrameOrigin(NSPoint(x: x, y: max(panel.frame.maxY - size.height, area.minY + 8)))
        window.orderFrontRegardless()
    }

    // MARK: Gathering pill

    private func updatePill() {
        guard state.gathering != nil, !panel.isVisible else { pill?.orderOut(nil); return }
        let note = pill ?? {
            let p = NSPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
            p.level = .floating
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = false
            p.becomesKeyOnlyIfNeeded = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            p.contentView = FirstClickHost(rootView: GatherPill { [weak self] in self?.show(quietly: false) }.environmentObject(state))
            pill = p
            return p
        }()
        let screen = status.button?.window?.screen ?? NSScreen.main
        guard let area = screen?.visibleFrame else { return }
        let icon = status.button?.window?.frame ?? .zero
        let right = icon.maxX > area.minX && icon.maxX <= area.maxX ? min(icon.maxX + 8, area.maxX - 4) : area.maxX - 4
        let size = NSSize(width: 420, height: 46)
        note.setFrame(NSRect(x: right - size.width, y: area.maxY - size.height - 2, width: size.width, height: size.height), display: true)
        note.orderFrontRegardless()
    }

    // MARK: Notes beside the pointer

    var iconFrame: CGRect? { status.button?.window?.frame }
    /// What macOS says about the icon, for `PopupTest`.
    var iconOnScreen: Bool { status.button?.window?.occlusionState.contains(.visible) ?? false }
    func closeBubble() { bubble.hide() }

    private func show(_ note: Note) {
        if let now = notes.add(note) { draw(now) }
    }

    private func nextNote() {
        toastCount += 1
        if let next = notes.next() { draw(next) } else { toast?.orderOut(nil) }
    }

    /// With a button, a note takes clicks.
    private func draw(_ n: Note) {
        let act = n.act.map { act in { [weak self] in self?.nextNote(); act() } }
        let view = FirstClickHost(rootView: PointerNote(text: n.words, button: n.button ?? "", beaky: !state.quiet, undo: act))
        let note = toast ?? {
            let p = NSPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
            p.level = .statusBar
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = false
            p.becomesKeyOnlyIfNeeded = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            toast = p
            return p
        }()
        note.contentView = view
        note.ignoresMouseEvents = act == nil
        let size = view.fittingSize
        note.setFrame(NSRect(origin: Placement.note(size, pointer: NSEvent.mouseLocation, of: Mac.displays()), size: size), display: true)
        note.alphaValue = 1
        note.orderFrontRegardless()
        toastCount += 1
        let shown = toastCount
        // A newer note keeps its own full time on screen.
        DispatchQueue.main.asyncAfter(deadline: .now() + n.stays) { [weak self] in
            guard let self, toastCount == shown else { return }
            nextNote()
        }
    }

    // MARK: Input

    @objc private func clicked() {
        guard NSApp.currentEvent?.type == .rightMouseUp else { return toggle() }
        let menu = NSMenu()
        menu.addItem(withTitle: state.paused ? "Resume" : "Pause remembering", action: #selector(pause), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Settings", action: #selector(settings), keyEquivalent: "").target = self
        menu.addItem(withTitle: "Manual", action: #selector(readManual), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Beaky", action: #selector(NSApplication.terminate), keyEquivalent: "q")
        status.menu = menu
        status.button?.performClick(nil)
        status.menu = nil
    }
    @objc private func readManual() { state.openManual(.start) }
    @objc private func pause() { state.paused.toggle() }
    @objc private func settings() { state.openSettings(); show(quietly: false) }

    /// Letting go of the shortcut's keys after stepping pastes the highlighted copy.
    private func letGo(_ e: NSEvent) {
        guard holding, !e.modifierFlags.isSuperset(of: state.shortcut.flags) else { return }
        holding = false
        guard stepped, panel.isVisible, case .list = state.screen else { return }
        stepped = false
        state.paste()
    }

    private func key(_ e: NSEvent) -> Bool {
        guard e.window === panel else { return false }
        holding = false
        let letter = e.characters(byApplyingModifiers: .command) ?? e.charactersIgnoringModifiers ?? ""
        let press = KeyPress(key: Int(e.keyCode), letter: letter.lowercased(), command: e.modifierFlags.contains(.command),
                             shift: e.modifierFlags.contains(.shift), control: e.modifierFlags.contains(.control),
                             option: e.modifierFlags.contains(.option), cap: e.characters(byApplyingModifiers: []) ?? "", held: e.isARepeat)
        if press.key == kVK_Escape { stepped = false }
        return state.press(press)
    }
}

/// Buttons on a note work on the first click, without first bringing the note forward.
final class FirstClickHost<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

@main
enum Main {
    @MainActor static func main() {
        if CommandLine.arguments.contains("--selftest") { SelfTest.run() }
        if CommandLine.arguments.contains("--flowtest") { Flows.run() }
        if CommandLine.arguments.contains("--reshapetest") { SelfTest.reshape() }
        if CommandLine.arguments.contains("--traytest") { TrayTest.run() }
        if CommandLine.arguments.contains("--hovertest") { HoverTest.run() }
        if CommandLine.arguments.contains("--popuptest") { PopupTest.run() }
        if CommandLine.arguments.contains("--dropsource") { DropTest.source() }
        if CommandLine.arguments.contains("--droptest") { DropTest.run() }
        if let i = CommandLine.arguments.firstIndex(of: "--picture") { Pictures.run(CommandLine.arguments.dropFirst(i + 1).first ?? "") }
        if UpdateTest.wanted { UpdateTest.run() }
        #if BEAKY_TEST
        FileHandle.standardError.write(Data("This copy is only for tests. Use one of their switches.\n".utf8))
        exit(64)
        #else
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        // An app without a menu bar still needs these for ⌘C, ⌘V and ⌘A in its own text fields.
        let bar = NSMenu(), item = NSMenuItem(), edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: #selector(PlainTextView.undo(_:)), keyEquivalent: "z")
        edit.addItem(withTitle: "Redo", action: #selector(PlainTextView.redo(_:)), keyEquivalent: "Z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll), keyEquivalent: "a")
        item.submenu = edit; bar.addItem(item); app.mainMenu = bar
        withExtendedLifetime(delegate) { app.run() }
        #endif
    }
}

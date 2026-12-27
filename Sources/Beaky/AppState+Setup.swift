import AppKit
import CryptoKit
import BeakyCore

/// The first launch, the Keychain, and the permission to paste.
extension AppState {
    /// Opened from the download: nothing is asked and nothing is kept until Beaky is in Applications, since macOS
    /// would forget the answers.
    func holdUntilMoved() -> Bool {
        misplaced = mac.misplaced()
        if misplaced { home() }
        return misplaced
    }

    func beginSetup() {
        let saved = Preferences.store
        if saved.object(forKey: "setupAt") == nil { historyAsked = !mac.keyIsNew() }
        let at = saved.object(forKey: "setupAt") as? Int ?? SetupStep.history.rawValue
        sentToSettings = saved.bool(forKey: "sentToSettings")
        if canPaste, sentToSettings { sent(false); justAllowed = at == SetupStep.done }
        if let step = SetupStep(rawValue: at) { go(to: step) }
        if at != SetupStep.history.rawValue || !historyAsked { openHistory() }
    }

    func go(to step: SetupStep?) {
        let next = SetupStep.arriving(at: step, canPaste: canPaste)
        setup = next
        Preferences.store.set(next?.rawValue ?? SetupStep.done, forKey: "setupAt")
        tryLanded = nil; tryText = ""
        home()
    }

    func afterHistory() { go(to: .paste) }

    func skipPasting() {
        pasteSkipped = true
        Preferences.store.set(true, forKey: "pasteSkipped")
        pasteWasAllowed = false
        sent(false)
        finishSetup()
    }

    func finishSetup() { justAllowed = false; go(to: nil) }

    func sent(_ on: Bool) {
        sentToSettings = on
        Preferences.store.set(on, forKey: "sentToSettings")
    }

    /// Asks the Keychain for the key away from the main thread, since macOS may wait for your answer first.
    /// Copies made in the meantime are kept.
    func openHistory() {
        guard safe != .opening, safe != .open else { return }
        safe = .opening
        let ask = mac.key
        Task { [weak self] in
            let key = await Task.detached { ask() }.value
            self?.historyOpened(with: key)
        }
    }

    /// Nil when the Keychain said no. Beaky then remembers only until it quits.
    func historyOpened(with key: SymmetricKey?) {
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

    // MARK: Permission to paste

    func checkPaste() {
        let now = mac.mayPaste()
        if now, !canPaste { justAllowed = true }
        if now, !pasteWasAllowed { pasteWasAllowed = true }
        if now != canPaste { canPaste = now }
        if now, pasteSkipped { pasteSkipped = false; Preferences.store.set(false, forKey: "pasteSkipped") }
        if now, setup == .paste { go(to: .tryIt) }
        let reopen = !now && mac.needsReopen()
        if reopen != needsReopen {
            needsReopen = reopen
            // System Settings is in front by now, so bring the last step back into view.
            if reopen, setup == .paste { showPanel?(true) }
        }
    }

    func canPasteNow() -> Bool { checkPaste(); return canPaste }

    /// What Settings asks you to fix.
    var needs: [Need] {
        let key: Need.Key = switch safe {
        case .open: .open
        case .opening: .asking
        case .locked, .refused: .missing
        }
        return Need.all(canPaste: canPaste, wentToAllow: needsReopen || sentToSettings, key: key)
    }

    var pasteList: PasteList { PasteList(major: mac.version.majorVersion, minor: mac.version.minorVersion) }

    /// Asks macOS the first time, which adds Beaky to its list. After that, or when macOS has no question, opens the list.
    func allowPasting() {
        sent(true)
        let first = !pasteAsked
        if first { pasteAsked = true; mac.askToPaste() }
        if !first || !pasteList.asksItself { mac.openPasteSettings() }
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
                self?.reply(.curious, "I could not reopen myself. Please quit me and open me again.")
            }
        }
    }

    /// Proves pasting works by pasting a line into the setup card, then puts your clipboard back as it was.
    func tryPaste() {
        let saved = clipboard.snapshot(), secret = clipboard.holdsSecret
        clipboard.write(text: "Beaky pasted this.")
        tryText = ""
        tryLanded = nil
        // A moment for the box to take the keyboard first.
        mac.after(0.15) { [weak self, mac, clipboard] in
            mac.pressPaste { [weak self] in
                clipboard.restore(saved, secret: secret)
                guard let self else { return }
                tryLanded = tryText.contains("Beaky pasted this.")
                if setup != nil { say(tryLanded == true ? .carry : .curious, tryLanded == true ? "Delivered. We are ready." : "Hmm. That did not land.") }
            }
        }
    }
}

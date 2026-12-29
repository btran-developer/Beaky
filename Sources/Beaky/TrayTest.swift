import AppKit
import BeakyCore

/// A Beaky with made-up copies on its tray, for a real agent to use. The folder `scenarios` has the requests for that agent.
/// It has its own clipboard, tray, folder and settings, so yours are not touched. It draws nothing.
///
/// Use, from the copy that `scripts/build.sh --test` makes: Beaky --traytest < copies.json. It prints one line of JSON when the tray is open,
/// and one with what it knows at each `kill -USR1`. It stays open until it is told to stop.
@MainActor
enum TrayTest {
    /// What a person does with one copy, in this order: copies it, says that it is no secret, and puts it on the tray.
    private struct Step: Decodable { let text: String, from: String, notSecret: Bool?, onTray: Bool? }

    private struct State: Encodable {
        struct Copy: Encodable { let text: String, kind: ClipKind, isOnTray: Bool }
        struct Event: Encodable { let agent: String, did: String, title: String }
        struct Waiting: Encodable { let agent: String, title: String, text: String }
        /// What a person would paste into their agent's settings.
        let settings: String
        let isOpen: Bool, copies: [Copy], events: [Event], waiting: [Waiting], pastes: Int, clipboard: String?
    }

    /// Kept while it runs.
    private static var signals: [DispatchSourceSignal] = []
    private static var inputs: UInt64 = 1, pastes = 0, front: String?

    static func run() -> Never {
        #if BEAKY_TEST
        guard let steps = try? JSONDecoder().decode([Step].self, from: FileHandle.standardInput.readDataToEndOfFile()) else {
            stop("Give it the copies as JSON: [{ \"text\": \"…\", \"from\": \"Notes\", \"onTray\": true }]")
        }
        let board = NSPasteboard(name: .init("app.beaky.test.clipboard"))
        board.clearContents()
        var mac = Mac()
        mac.board = board
        mac.frontApp = { front.map { ($0, nil) } }
        mac.inputCount = { inputs }
        mac.mayPaste = { true }
        mac.needsReopen = { false }
        mac.pressPaste = { done in pastes += 1; done?() }
        let s = AppState(vault: Vault(folder: FileManager.default.temporaryDirectory.appendingPathComponent("beaky-tray-test"), key: nil), mac: mac)
        s.watchTray() // Clears what an earlier test left behind.

        for step in steps {
            (front, inputs) = (step.from, inputs + 2)
            board.clearContents()
            board.setString(step.text, forType: .string)
            s.clipboard.look()
            guard let clip = s.history.clips.first, clip.text == step.text else { stop("Beaky did not keep a copy from \(step.from)") }
            if step.notSecret == true { s.notSecret(clip) }
            if step.onTray == true, let now = s.history.clips.first { s.putOnTray(now) }
        }
        s.copyTrayCommand(forClaude: false)
        let settings = board.string(forType: .string) ?? ""
        board.clearContents()

        func tell() {
            s.everySecond()
            let onTray = Set(s.onTray.map(\.id))
            let state = State(
                settings: settings, isOpen: s.trayCloses != nil,
                copies: s.history.clips.map { .init(text: $0.text, kind: $0.kind, isOnTray: onTray.contains($0.id)) },
                events: s.trayLog.map {
                    switch $0.what {
                    case .read(let title): return .init(agent: $0.agent, did: "read", title: title)
                    case .gave(let title, _): return .init(agent: $0.agent, did: "gave", title: title)
                    }
                },
                waiting: s.handedBack.compactMap { if case .gave(let title, let text) = $0.what { return .init(agent: $0.agent, title: title, text: text) } else { return nil } },
                pastes: pastes, clipboard: board.string(forType: .string))
            guard let line = try? JSONEncoder().encode(state) else { stop("Beaky could not say what it knows") }
            FileHandle.standardOutput.write(line + Data("\n".utf8))
        }
        on(SIGUSR1) { tell() }
        on(SIGTERM) {
            s.quitting()
            for b in [board, mac.tray, mac.trayBack] { b.releaseGlobally() }
            exit(0)
        }
        let second = Timer(timeInterval: 1, repeats: true) { _ in MainActor.assumeIsolated { s.everySecond() } }
        RunLoop.main.add(second, forMode: .common)
        tell()
        while true { RunLoop.main.run(until: Date() + 60) }
        #else
        stop("This would use the tray of the Beaky that you have open. Make a copy for tests with scripts/build.sh --test")
        #endif
    }

    private static func on(_ signal: Int32, _ work: @escaping @MainActor () -> Void) {
        Darwin.signal(signal, SIG_IGN)
        let source = DispatchSource.makeSignalSource(signal: signal, queue: .main)
        source.setEventHandler { MainActor.assumeIsolated { work() } }
        source.resume()
        signals.append(source)
    }

    private static func stop(_ why: String) -> Never {
        FileHandle.standardError.write(Data((why + "\n").utf8))
        exit(1)
    }
}

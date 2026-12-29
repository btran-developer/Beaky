import AppKit
import CryptoKit
import Darwin
import BeakyCore

/// Checks the promises that only a real Mac can prove. Run with `scripts/selftest.sh`.
/// It uses its own private clipboard and folder, so your copies are not touched.
@MainActor
enum SelfTest {
    static var failed = 0

    static func check(_ name: String, _ ok: Bool, _ detail: String = "") {
        if !ok { failed += 1 }
        print("\(ok ? "PASS" : "FAIL")  \(name)\(detail.isEmpty ? "" : ": \(detail)")")
    }

    /// Runs each way of reworking a copy on made-up text. Use: Beaky --reshapetest
    static func reshape() -> Never {
        let s = AppState(vault: Vault(folder: FileManager.default.temporaryDirectory.appendingPathComponent("beaky-reshape-test"), key: nil))
        let samples = ["Order 1041 for Priya in Leeds has 3 boxes, due 4 May. Order 1042 for Sam in York has 12 boxes, due 9 May. Order 1043 for Dana in Hull has 7 boxes, due 11 May.",
                       "The design review moved to Tuesday 5 January at 2:30 PM. Slides are due Monday 4 January by noon. The refund of $84.50 should arrive by Friday."]
        print("AI on this Mac is \(Reshape.ready ? "ready" : "not available")")
        for text in samples where Reshape.ready {
            for how in Reshape.allCases {
                let start = Date()
                s.reshape(Clip(kind: .text, text: text), how)
                var result: String?
                while result == nil, Date().timeIntervalSince(start) < 60 {
                    RunLoop.main.run(until: Date() + 0.1)
                    if case .reshape(_, _, let r?) = s.screen { result = r }
                }
                print("--- \(how.rawValue), \(Int(Date().timeIntervalSince(start))) s\n\(result.map { $0.isEmpty ? "(declined)" : $0 } ?? "(no answer)")")
                if let result, !result.isEmpty { print("not in the copy: \(Grounding.strayNumbers(in: result, from: text)), left out: \(Grounding.leftOut(of: result, from: text, timesOnly: how == .dates))") }
            }
        }
        exit(0)
    }

    static func run() -> Never {
        let sandboxed = ProcessInfo.processInfo.environment["APP_SANDBOX_CONTAINER_ID"] != nil
        check("Runs inside the macOS sandbox", sandboxed)
        let error = connectError()
        check("macOS refuses an internet connection", error == EPERM, String(cString: strerror(error)))

        // The real home folder, which the signature opens only for Beaky's own skill. Your agents stay as they are.
        let home = getpwuid(getuid()).map { String(cString: $0.pointee.pw_dir) } ?? ""
        for place in [".claude/skills", ".agents/skills"] {
            let made = mkdir("\(home)/\(place)/beaky-test", 0o755)
            check("macOS keeps Beaky from other skills in ~/\(place)", made != 0 && errno != EEXIST)
        }
        let skill = AgentSkill(home: home, command: "/made-up/beaky-tray")
        if skill.state == .missing {
            let problem = skill.connect(), connected = skill.state == .connected, left = skill.disconnect()
            check("Connect and Disconnect work in the real home folder", problem == nil && connected && left == nil && skill.state == .missing, [problem, left].compactMap { $0 }.joined(separator: " "))
        }

        // Vault: a saved file must not contain the words, and must need the right key.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("beaky-test-\(UUID())")
        defer { try? FileManager.default.removeItem(at: folder) }
        var h = History()
        h.add(Clip(kind: .text, text: "harbour lane words"))
        h.add(Clip(kind: .secret, text: "do-not-save-this"))
        let vault = Vault(folder: folder, key: SymmetricKey(size: .bits256))
        vault.save(h)
        let raw = (try? Data(contentsOf: folder.appendingPathComponent("history.beaky"))) ?? Data()
        check("History on disk is scrambled", !raw.isEmpty && raw.range(of: Data("harbour".utf8)) == nil)
        check("History opens again, without the secret", vault.load().map(\.text) == ["harbour lane words"])
        check("A wrong key opens nothing", Vault(folder: folder, key: SymmetricKey(size: .bits256)).load().isEmpty)

        // Clipboard, on a private board.
        let board = NSPasteboard(name: .init("beaky-test-\(UUID())"))
        var mac = Mac()
        mac.board = board
        let clip = Clipboard(mac: mac)
        var got: [Copy] = []
        clip.onCopy = { got.append($0) }
        func put(_ s: String, _ extra: String? = nil) {
            board.clearContents()
            let i = NSPasteboardItem()
            i.setString(s, forType: .string)
            if let extra { i.setData(Data(), forType: .init(extra)) }
            board.writeObjects([i]); clip.look()
        }
        put("hello")
        check("Sees a copy", got.last?.text == "hello")
        put("hunter2", "org.nspasteboard.ConcealedType")
        check("Skips what a password manager marks private", got.count == 1)
        clip.write(text: "mine"); clip.look()
        check("Ignores its own writes", got.count == 1)

        // Swap alarm with the real input counter: nothing is pressed between these two.
        var watcher = SwapWatcher()
        put("GB82 WEST 1234 5698 7654 32")
        _ = watcher.observe(got.last!.text!, inputCount: got.last!.inputCount)
        put("DE89 3704 0044 0532 0130 00")
        check("Swap alarm catches a program changing the clipboard",
              watcher.observe(got.last!.text!, inputCount: got.last!.inputCount) != nil)
        board.releaseGlobally()
        let count = Clipboard.inputCount()
        check("Can read the key and click counter", count > 0, "\(count)")

        // Names, on this Mac only.
        let samples = [
            ("Dana Okafor was charged twice, please tell Marcus Lee.", ["Dana Okafor", "Marcus Lee"]),
            ("Hi Priya, can you ask John Smith to call Maria Garcia?", ["Priya", "John Smith", "Maria Garcia"]),
            ("The invoice for Wei Zhang was sent to Fatima Al-Sayed on Monday.", ["Wei Zhang", "Fatima Al-Sayed"]),
            ("Thanks, Sam Rivera", ["Sam Rivera"]),
        ]
        var hit = 0, all = 0
        for (text, want) in samples {
            let found = OnDevice.names(in: text)
            all += want.count
            hit += want.filter { w in found.contains { $0.contains(w) } }.count
            print("      names in “\(text)” → \(found)")
        }
        print("INFO  Finds \(hit) of \(all) names without the internet")

        for m in ["perched", "curious", "carry", "guard", "alarm", "sleep", "pebble"] where Art.beaky(Mood(rawValue: m)!).size.width < 10 {
            check("Beaky can be drawn: \(m)", false)
        }
        check("Keychain gives a key", Keychain.key() != nil)
        for s in Shortcut.allCases { print("INFO  Shortcut \(s.rawValue) is \(s.isFree ? "free" : "used by another app")") }
        print("INFO  Allowed to press paste: \(Paster.allowed)")
        if #available(macOS 15.4, *) { print("INFO  Clipboard privacy setting: \(NSPasteboard.general.accessBehavior.rawValue)") }
        print(failed == 0 ? "ALL PASSED" : "\(failed) FAILED")
        exit(failed == 0 ? 0 : 1)
    }

    /// Tries to reach a public address. The sandbox should refuse before anything leaves the Mac.
    static func connectError() -> Int32 {
        let s = socket(AF_INET, SOCK_STREAM, 0)
        guard s >= 0 else { return errno }
        defer { close(s) }
        _ = fcntl(s, F_SETFL, O_NONBLOCK)
        var a = sockaddr_in()
        a.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        a.sin_family = sa_family_t(AF_INET)
        a.sin_port = in_port_t(443).bigEndian
        inet_pton(AF_INET, "1.1.1.1", &a.sin_addr)
        let r = withUnsafePointer(to: &a) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { connect(s, $0, socklen_t(MemoryLayout<sockaddr_in>.size)) }
        }
        return r == 0 ? 0 : errno
    }
}

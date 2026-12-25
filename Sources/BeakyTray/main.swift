import AppKit
import BeakyCore

// A coding agent starts this small helper to reach the tray. It is sandboxed with no network, like Beaky itself,
// and sees only the private clipboard that Beaky puts the shared clips on.

let type = NSPasteboard.PasteboardType(Tray.type)

func openTray() -> Tray? {
    NSPasteboard(name: .init(Tray.board)).data(forType: type).flatMap { try? JSONDecoder().decode(Tray.self, from: $0) }
}

/// Leaves a note for Beaky, after any that it has not picked up yet.
func report(_ event: TrayEvent) {
    let board = NSPasteboard(name: .init(Tray.backBoard))
    let waiting = board.data(forType: type).flatMap { try? JSONDecoder().decode([TrayEvent].self, from: $0) } ?? []
    guard let data = try? JSONEncoder().encode(Array((waiting + [event]).suffix(50))) else { return }
    board.clearContents()
    board.setData(data, forType: type)
}

let server = TrayServer(tray: openTray, report: report)
while let line = readLine() {
    autoreleasepool {
        guard let reply = server.answer(line) else { return }
        FileHandle.standardOutput.write(Data((reply + "\n").utf8))
    }
}

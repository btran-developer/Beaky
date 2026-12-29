import AppKit
import BeakyCore

// A coding agent runs this small command to use the tray. It is sandboxed with no network, like Beaky itself,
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

let agent = TrayCommand.agent(in: ProcessInfo.processInfo.environment)
let answer = TrayCommand(agent: agent, tray: openTray, report: report)
    .run(Array(CommandLine.arguments.dropFirst())) { FileHandle.standardInput.readDataToEndOfFile() }
FileHandle.standardOutput.write(answer.out)
if !answer.problem.isEmpty { FileHandle.standardError.write(Data((answer.problem + "\n").utf8)) }
exit(answer.code)

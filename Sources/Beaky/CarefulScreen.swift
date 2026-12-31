import SwiftUI
import BeakyCore

/// A command that could do harm. When you copy one, you only decide whether to keep it. When you paste one, you decide about the paste.
struct CarefulScreen: View {
    @EnvironmentObject var s: AppState
    let text: String, risk: Risk, source: String?
    var body: some View {
        Head(title: "Check this command", help: .guards)
        Padded {
            // On a line of its own, since where it came from matters most here.
            if let source { Text("Copied from \(source)").font(.label).fixedSize(horizontal: false, vertical: true) }
            Preview(text: Text(SecretDetector.readable(text)).font(.mono), edge: .warn)
            Text("What it does").font(.system(size: 14, weight: .semibold))
            Bullets(items: risk.reasons)
            if s.askedOnCopy {
                HStack {
                    Button("Keep it") { s.keepRisky() }.big(.main).keyboardShortcut(.defaultAction)
                    Button("Forget it") { s.clearRisky(text) }.big(.danger)
                    Button("Stop warning me") { s.stopWarning(about: text) }.big()
                }
            } else {
                GoesTo()
                Button("Don’t paste, forget it") { s.clearRisky(text) }.big(.ink).keyboardShortcut(.defaultAction)
                HStack {
                    Button("\(s.pasteWord), don’t run") { s.pasteWithoutRunning(text) }.big()
                    Button("Stop warning me") { s.stopWarning(about: text) }.big(.danger)
                }
            }
        }
        Foot(s.askedOnCopy ? "Nothing is pasted yet. Beaky asks again when you paste it from this window, but Command V alone pastes it without asking."
             : "“Stop warning me” is only for this command, and pastes nothing.")
    }
}

/// Where a paste goes. Beaky can't see your cursor, only the app it is in.
struct GoesTo: View {
    @EnvironmentObject var s: AppState
    var body: some View {
        if s.canPaste, let app = s.goesTo {
            Text("Pastes where your cursor is in \(Text(app).bold()).").font(.small).foregroundStyle(Color.soft)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

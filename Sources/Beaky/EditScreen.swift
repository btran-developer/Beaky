import SwiftUI
import BeakyCore

/// Fixes a copy before it is pasted: a typo, the capitals, or JSON that is all on one line.
struct EditScreen: View {
    @EnvironmentObject var s: AppState
    let clip: Clip
    @StateObject private var editor: Editor
    /// About the last click on Tidy JSON. Gone once you type.
    @State private var said: (words: String, wrong: Bool)?

    /// The flows bring an `Editor` of their own, to reach the box.
    init(clip: Clip, editor: Editor? = nil) {
        self.clip = clip
        _editor = StateObject(wrappedValue: editor ?? Editor())
    }

    var body: some View {
        let draft = s.draft ?? Draft(clip)
        Head(title: "Edit before pasting", help: .edit, back: s.leaveEdit)
        Padded {
            EditorView(text: Binding(get: { s.draft?.text ?? clip.text }, set: { s.draft?.text = $0; said = nil }),
                       editor: editor, isCode: clip.kind != .text || TidyJSON.fits(clip.text))
                .frame(height: 210)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.edge))
            HStack(spacing: 8) {
                Menu("Capitals") {
                    ForEach(Capitals.allCases, id: \.self) { way in Button(way.rawValue) { editor.change(way.apply) } }
                }
                .fixedSize().hand().help("Select a part first to change only that")
                if TidyJSON.fits(draft.text) { Button("Tidy JSON") { tidy(draft.text) }.little() }
                Spacer(minLength: 0)
            }
            if let said {
                Text(said.words).font(.label).foregroundStyle(said.wrong ? Color.warn : .teal).fixedSize(horizontal: false, vertical: true)
            }
            Text(note).font(.small).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button { s.pasteEdited() } label: { keyed(s.pasteWord, "⌘↩") }.big(.main).keyboardShortcut(.return, modifiers: .command)
                Button { s.saveEdited() } label: { keyed("Save", "⌘S") }.big().keyboardShortcut("s", modifiers: .command).disabled(!draft.changed)
            }
            .disabled(draft.isEmpty)
        }
    }

    private var note: String {
        "\(s.pasteWord) leaves the copy in your list as it was. Save changes it there.\(clip.rtf == nil ? "" : " A changed copy loses its fonts and colors.")"
    }

    private func tidy(_ text: String) {
        switch TidyJSON.tidy(text) {
        case .success(let tidy):
            editor.change(all: true) { _ in tidy }
            said = (tidy == text ? "Already tidy." : "Tidied. Only the spacing changed.", false)
        case .failure(let fault):
            editor.show(fault.at)
            said = ("Line \(fault.line): \(fault.words).", true)
        }
    }
}

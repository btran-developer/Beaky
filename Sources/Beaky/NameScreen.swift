import SwiftUI
import BeakyCore

/// Gives a copy a name, or changes the one it has.
struct NameScreen: View {
    @EnvironmentObject var s: AppState
    let clip: Clip
    @State private var typed: String
    @FocusState private var typing: Bool

    init(clip: Clip) {
        self.clip = clip
        _typed = State(initialValue: clip.name ?? "")
    }

    var body: some View {
        let empty = Clip.name(from: typed) == nil
        Head(title: clip.name == nil ? "Give it a name" : "Change the name", help: .nest, back: s.home)
        Padded {
            Label2("The copy")
            Box {
                HStack(alignment: .top, spacing: 9) {
                    Image(systemName: clip.kind.symbol).font(.system(size: 13)).frame(width: 20, height: 18).accessibilityLabel(clip.kind.name)
                    Text(clip.title).font(clip.kind == .code ? .mono : .main).lineLimit(2)
                }
            }
            Label2("Its name").padding(.top, 4)
            VStack(alignment: .leading, spacing: 5) {
                // Grows with a long name, so you can always read all of it.
                TextField("Such as Home address", text: $typed, axis: .vertical).textFieldStyle(.plain).font(.system(size: 15)).focused($typing)
                    .accessibilityLabel("Its name")
                    .padding(.horizontal, 12).padding(.vertical, 9)
                    .overlay(RoundedRectangle(cornerRadius: 9).stroke(Color.edge))
                    .onChange(of: typed) { _, now in if now.count > Clip.longestName { typed = String(now.prefix(Clip.longestName)) } }
                Text(note).font(.small).foregroundStyle(Color.soft).fixedSize(horizontal: false, vertical: true)
            }
            Button(empty && clip.name != nil ? "Remove the name" : "Save the name") { s.saveName(typed, for: clip) }.big(.main)
                .keyboardShortcut(.defaultAction).disabled(empty && clip.name == nil)
        }
        .onAppear { typing = true }
    }

    private var note: String {
        if typed.count >= Clip.longestName { return "That is as long as a name can be." }
        return clip.pinned ? "Type it in the list to find this copy." : "Type it in the list to find this copy. Naming it pins it too."
    }
}

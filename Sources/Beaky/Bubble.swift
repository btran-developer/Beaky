import AppKit
import SwiftUI
import BeakyCore

/// Where Beaky comes out to tell you something: from under its icon in the menu bar, or the corner beside it, so it never seems to come from nowhere.
/// It never takes the keyboard, and clicks go through it unless it has a button.
@MainActor
final class BubblePanel {
    private var panel: NSPanel?
    private var up: Message?
    /// One that waits until the message that is up has gone.
    private var next: (message: Message, act: (() -> Void)?)?
    /// The icon in the menu bar, and the display you are looking at. Asked each time, since both can change.
    var icon: () -> CGRect? = { nil }
    var display: () -> Display? = { nil }

    func show(_ message: Message, act: (() -> Void)?) {
        if let up, message.waits(for: up) { next = (message.after(next?.message), act); return }
        let message = message.after(up)
        close()
        guard let display = display() else { return }
        let note = NSPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
        note.isReleasedWhenClosed = false
        note.level = .statusBar
        note.backgroundColor = .clear
        note.isOpaque = false
        note.hasShadow = false
        note.becomesKeyOnlyIfNeeded = true
        note.hidesOnDeactivate = false
        note.appearance = NSAppearance(named: .aqua)
        note.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        note.ignoresMouseEvents = act == nil
        let view = FirstClickHost(rootView: SpeechBubble(message: message, act: act.map { act in { [weak self] in self?.hide(); act() } }))
        note.contentView = view
        let size = view.fittingSize
        note.setFrame(NSRect(origin: Placement.bubble(size, beaky: SpeechBubble.beakyFromRight, icon: icon(), on: display), size: size), display: true)
        note.orderFrontRegardless()
        (panel, up) = (note, message)
        // A newer one keeps its own full time on screen. The half second is for an animation that starts late.
        DispatchQueue.main.asyncAfter(deadline: .now() + message.stays + SpeechBubble.leaves + 0.5) { [weak self, weak note] in
            guard let self, let note, panel === note else { return }
            hide()
        }
    }

    /// You are in Beaky now, and its window says the rest. One with a button stays, since the window may not have it.
    func windowOpened() { if up?.button == nil { hide() } }

    /// Takes it away, and brings the one that waited.
    func hide() {
        close()
        guard let (message, act) = next else { return }
        next = nil
        show(message, act: act)
    }

    private func close() {
        panel?.orderOut(nil)
        panel?.contentView = nil
        (panel, up) = (nil, nil)
    }
}

/// Beaky drops in from the top edge, then speaks.
struct SpeechBubble: View {
    let message: Message
    var act: (() -> Void)?
    /// Drawn as it looks once it is there, for a picture.
    var still = false
    @State private var here = false
    @State private var speaking = false
    @Environment(\.accessibilityReduceMotion) private var calm

    private var mood: Mood {
        switch message.news {
        case .secret: .guarding
        case .answer, .agent: .carry
        case .habit: .curious
        }
    }

    /// How long going away takes.
    static let leaves = 0.4
    private static let beaky: CGFloat = 84, edge: CGFloat = 14
    /// From the middle of Beaky to the right side, to line it up with the icon.
    static let beakyFromRight = edge + beaky / 2

    var body: some View {
        let isHere = still || here, speaks = still || speaking
        HStack(alignment: .top, spacing: 2) {
            VStack(alignment: .leading, spacing: 3) {
                Text(message.title).font(.heading)
                Text(message.words).font(.main).fixedSize(horizontal: false, vertical: true)
                if let button = message.button, let act {
                    Button(button, action: act).buttonStyle(BigButton(kind: .main, fill: false, small: true)).padding(.top, 5)
                }
            }
            .foregroundStyle(Color.ink)
            .frame(width: 236, alignment: .leading)
            .padding(.leading, 16).padding(.trailing, 14 + BubbleShape.tail).padding(.vertical, 12)
            .background {
                BubbleShape().fill(.white).shadow(color: .black.opacity(0.28), radius: 9, y: 3)
                BubbleShape().stroke(Color.ink, lineWidth: 2)
            }
            .padding(.top, 8)
            .scaleEffect(speaks || calm ? 1 : 0.6, anchor: .topTrailing)
            .opacity(speaks ? 1 : 0)
            Image(nsImage: Art.beaky(mood)).resizable().scaledToFit().frame(width: Self.beaky)
                .shadow(color: .black.opacity(0.22), radius: 5, y: 2)
                .offset(y: isHere || calm ? 0 : -(Self.beaky + 30))
                .opacity(isHere || !calm ? 1 : 0)
                .accessibilityHidden(true)
        }
        .padding(.leading, 20).padding(.trailing, Self.edge).padding(.bottom, 20).padding(.top, 4)
        .fixedSize()
        .accessibilityElement(children: .contain)
        .task {
            guard !still else { return }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.62)) { here = true }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7).delay(0.25)) { speaking = true }
            try? await Task.sleep(for: .seconds(message.stays))
            withAnimation(.easeIn(duration: Self.leaves / 2)) { speaking = false }
            withAnimation(.easeIn(duration: Self.leaves * 0.7).delay(Self.leaves * 0.3)) { here = false }
        }
    }
}

/// A rounded box with a tail on the right that points at Beaky.
private struct BubbleShape: Shape {
    static let tail: CGFloat = 12
    func path(in r: CGRect) -> Path {
        let box = CGRect(x: r.minX, y: r.minY, width: r.width - Self.tail, height: r.height)
        var tail = Path()
        tail.move(to: CGPoint(x: box.maxX - 2, y: box.minY + 24))
        tail.addLine(to: CGPoint(x: r.maxX, y: box.minY + 36))
        tail.addLine(to: CGPoint(x: box.maxX - 2, y: box.minY + 44))
        tail.closeSubpath()
        return Path(roundedRect: box, cornerRadius: 14).union(tail)
    }
}

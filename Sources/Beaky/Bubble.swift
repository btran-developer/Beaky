import AppKit
import SwiftUI
import BeakyCore

/// Where Beaky comes out to tell you something: always from under its icon in the menu bar, so it never seems to come from nowhere.
/// It takes no clicks and no keys, so it can't get in the way of what you are doing.
@MainActor
final class BubblePanel {
    private var panel: NSPanel?
    private var count = 0

    func show(_ title: String, _ words: String, under icon: NSRect) {
        let note = panel ?? {
            let p = NSPanel(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless], backing: .buffered, defer: true)
            p.level = .statusBar
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = false
            p.ignoresMouseEvents = true
            p.hidesOnDeactivate = false
            p.appearance = NSAppearance(named: .aqua)
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel = p
            return p
        }()
        // On the screen you are using, which may not be the one with the icon.
        let mouse = NSEvent.mouseLocation
        guard let area = (NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main)?.visibleFrame else { return }
        let view = NSHostingView(rootView: SpeechBubble(title: title, words: words))
        note.contentView = view
        let size = view.fittingSize, right = area.maxX - size.width
        let placed = icon.width > 0 && icon.minX > area.minX && icon.maxX <= area.maxX
        let x = placed ? min(max(icon.midX - size.width + SpeechBubble.beakyFromRight, area.minX), right) : right
        note.setFrame(NSRect(x: x, y: area.maxY - size.height, width: size.width, height: size.height), display: true)
        note.orderFrontRegardless()
        count += 1
        let shown = count
        // A newer one keeps its own full time on screen. The half second is for an animation that starts late.
        DispatchQueue.main.asyncAfter(deadline: .now() + SecretNotice.stays + SpeechBubble.leaves + 0.5) { [weak self] in
            guard let self, count == shown else { return }
            hide()
        }
    }

    func hide() { panel?.orderOut(nil) }
}

/// Beaky drops in from the top edge, then speaks.
struct SpeechBubble: View {
    let title: String, words: String
    /// Drawn as it looks once it is there, for a picture.
    var still = false
    @State private var here = false
    @State private var speaking = false
    @Environment(\.accessibilityReduceMotion) private var calm

    /// How long going away takes.
    static let leaves = 0.4
    private static let beaky: CGFloat = 84, edge: CGFloat = 14
    /// From the middle of Beaky to the right side, to line it up with the icon.
    static let beakyFromRight = edge + beaky / 2

    var body: some View {
        let isHere = still || here, speaks = still || speaking
        HStack(alignment: .top, spacing: 2) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.heading)
                Text(words).font(.main).fixedSize(horizontal: false, vertical: true)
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
            Image(nsImage: Art.beaky(.guarding)).resizable().scaledToFit().frame(width: Self.beaky)
                .shadow(color: .black.opacity(0.22), radius: 5, y: 2)
                .offset(y: isHere || calm ? 0 : -(Self.beaky + 30))
                .opacity(isHere || !calm ? 1 : 0)
                .accessibilityHidden(true)
        }
        .padding(.leading, 20).padding(.trailing, Self.edge).padding(.bottom, 20).padding(.top, 4)
        .fixedSize()
        .accessibilityElement(children: .combine)
        .task {
            guard !still else { return }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.62)) { here = true }
            withAnimation(.spring(response: 0.3, dampingFraction: 0.7).delay(0.25)) { speaking = true }
            try? await Task.sleep(for: .seconds(SecretNotice.stays))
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

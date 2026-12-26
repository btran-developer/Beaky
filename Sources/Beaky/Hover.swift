import AppKit
import SwiftUI

/// Tells when the pointer is over a control, and turns it into the pointing hand.
/// SwiftUI's own hover needs the app or window to be active, and Beaky's windows float over the app you are using.
struct HoverSensor: NSViewRepresentable {
    var on: (Bool) -> Void

    func makeNSView(context: Context) -> Sensor { let v = Sensor(); v.on = on; return v }
    func updateNSView(_ view: Sensor, context: Context) { view.on = on }

    final class Sensor: NSView {
        var on: ((Bool) -> Void)?
        private(set) var inside = false

        // Since macOS 14 a view's visible part can reach past its edges, so without this every sensor would cover the whole window.
        override init(frame: NSRect) { super.init(frame: frame); clipsToBounds = true }
        required init?(coder: NSCoder) { nil }

        // Clicks go to the control itself.
        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            trackingAreas.forEach(removeTrackingArea)
            addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .cursorUpdate, .activeAlways, .inVisibleRect], owner: self))
        }

        override func mouseEntered(with event: NSEvent) { set(true) }
        override func mouseMoved(with event: NSEvent) { set(true) }
        override func cursorUpdate(with event: NSEvent) { set(true) }
        override func mouseExited(with event: NSEvent) { set(false) }
        // A click can replace the screen while the pointer is still over the button.
        override func viewWillMove(toWindow window: NSWindow?) {
            super.viewWillMove(toWindow: window)
            if window == nil, inside { set(false) }
        }

        private func set(_ now: Bool) {
            if now { NSCursor.pointingHand.set() } else if inside { NSCursor.arrow.set() }
            guard now != inside else { return }
            inside = now
            on?(now)
        }
    }
}

extension View {
    /// The pointing hand, for controls that macOS draws itself, such as menus and switches.
    func hand() -> some View { background(HoverSensor { _ in }) }

    /// For anything clickable that has its own look: a tint while the pointer is over it, and a darker one while pressed.
    func tinted(pressed: Bool, corner: CGFloat) -> some View { modifier(Tint(pressed: pressed, corner: corner)) }
}

private struct Tint: ViewModifier {
    @Environment(\.isEnabled) private var enabled
    @State private var over = false
    let pressed: Bool, corner: CGFloat

    func body(content: Content) -> some View {
        content
            .overlay {
                RoundedRectangle(cornerRadius: corner).fill(Color.ink.opacity(!enabled ? 0 : pressed ? 0.18 : over ? 0.08 : 0)).allowsHitTesting(false)
            }
            .opacity(enabled ? 1 : 0.45)
            .background { if enabled { HoverSensor { over = $0 } } }
    }
}

/// Icons, tabs and rows.
struct BareButton: ButtonStyle {
    var corner: CGFloat = 6
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle()).tinted(pressed: configuration.isPressed, corner: corner)
    }
}

/// Words that act like a button, inside a line of text or a row. The tint reaches past the words, so they still line up with what is around them.
struct WordButton: ButtonStyle {
    var color = Color.teal, font = Font.label
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(font).foregroundStyle(color)
            .padding(.horizontal, 6).frame(minHeight: 24).contentShape(Rectangle())
            .tinted(pressed: configuration.isPressed, corner: 6)
            .padding(.horizontal, -6)
    }
}

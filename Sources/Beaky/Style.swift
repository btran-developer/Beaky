import AppKit
import SwiftUI
import BeakyCore

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let ink = Color(hex: 0x12161B), teal = Color(hex: 0x0B6B7E), gold = Color(hex: 0xF2B92B), warn = Color(hex: 0xA93A1B)
    static let soft = Color(hex: 0x55626B), rule = Color(hex: 0xD8E0E3), pale = Color(hex: 0xEEF3F4), sky = Color(hex: 0xD5E4EE)
    static let edge = Color(hex: 0x70858E), picked = Color(hex: 0xDCEBEE)
    static let old = Color(hex: 0xFBE0D6), new = Color(hex: 0xCDE7EC)
}

extension Font {
    static let title = Font.system(size: 19, weight: .bold, design: .rounded)
    static let heading = Font.system(size: 16, weight: .bold, design: .rounded)
    static let main = Font.system(size: 14)
    static let small = Font.system(size: 12)
    static let label = Font.system(size: 12, weight: .semibold)
    static let mono = Font.system(size: 13, design: .monospaced)
}

@MainActor
enum Art {
    private static var cache: [String: NSImage] = [:]

    static func beaky(_ mood: Mood) -> NSImage {
        if let i = cache[mood.rawValue] { return i }
        let image = NSImage(data: Data((BeakyArt.svg[mood.rawValue] ?? "").utf8)) ?? NSImage()
        cache[mood.rawValue] = image
        return image
    }

    static func menuBar(_ mood: Mood) -> NSImage {
        let i = beaky(mood).copy() as! NSImage
        i.size = NSSize(width: 20, height: 20)
        return i
    }
}

struct BigButton: ButtonStyle {
    enum Kind { case main, quiet, danger, ink, hint }
    var kind = Kind.quiet
    var fill = true, small = false

    func makeBody(configuration: Configuration) -> some View {
        let (back, front, edge): (Color, Color, Color) = switch kind {
        case .main: (.teal, .white, .teal)
        case .quiet: (.white, .ink, .edge)
        case .danger: (.white, .warn, .warn)
        case .ink: (.ink, .white, .ink)
        case .hint: (.white, .teal, .teal)
        }
        configuration.label
            .font(.system(size: small ? 12.5 : 13.5, weight: .semibold))
            // Buttons in a row share the space by what their words need, so none is cut off.
            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, fill ? 8 : 12).frame(maxWidth: fill ? .infinity : nil, minHeight: small ? 26 : 36)
            .foregroundStyle(front)
            .background(back, in: RoundedRectangle(cornerRadius: small ? 7 : 9))
            .overlay(RoundedRectangle(cornerRadius: small ? 7 : 9).strokeBorder(edge))
            .contentShape(Rectangle())
            .tinted(pressed: configuration.isPressed, corner: small ? 7 : 9)
    }
}

extension View {
    /// A button's word with its key beside it, so the keys are learned by looking.
    func keyed(_ word: String, _ key: String) -> some View {
        HStack(spacing: 5) { Text(word); Text(key).opacity(0.65) }
    }
    func big(_ kind: BigButton.Kind = .quiet, fill: Bool = true) -> some View { buttonStyle(BigButton(kind: kind, fill: fill)) }
    /// For a button at the end of a row, such as in Settings.
    func little() -> some View { buttonStyle(BigButton(fill: false, small: true)) }
}

struct Box<Content: View>: View {
    var edge = Color.rule
    @ViewBuilder var content: Content
    var body: some View {
        content.frame(maxWidth: .infinity, alignment: .leading).padding(12)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(edge))
    }
}

struct Head: View {
    @EnvironmentObject var s: AppState
    let title: String
    var note = ""
    var help: ManualPage?
    var back: (() -> Void)?
    var body: some View {
        HStack(spacing: 8) {
            if let back {
                Button(action: back) { Image(systemName: "chevron.left").font(.system(size: 13, weight: .bold)).frame(width: 24, height: 24).contentShape(Rectangle()) }
                    .buttonStyle(BareButton()).help("Back").accessibilityLabel("Back")
            }
            // The title stays whole on one line. A long note is cut instead.
            Text(title).font(.heading).lineLimit(1).layoutPriority(1)
            Spacer(minLength: 0)
            Text(note).font(.small).foregroundStyle(Color.soft).lineLimit(1)
            if let help {
                Button { s.openManual(help) } label: { Image(systemName: "questionmark.circle").font(.system(size: 15)).foregroundStyle(Color.soft).frame(width: 24, height: 24).contentShape(Rectangle()) }
                    .buttonStyle(BareButton()).help("How this works").accessibilityLabel("How this works")
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 13)
        .overlay(alignment: .bottom) { Color.rule.frame(height: 1) }
    }
}

struct Foot<More: View>: View {
    let text: String, more: More
    init(_ t: String, @ViewBuilder more: () -> More) { text = t; self.more = more() }
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(text).font(.small).foregroundStyle(Color(hex: 0x3D4A52)).fixedSize(horizontal: false, vertical: true)
            more
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16).padding(.vertical, 11).background(Color.pale)
    }
}

extension Foot where More == EmptyView {
    init(_ t: String) { self.init(t) { EmptyView() } }
}

/// As tall as its content, up to a limit. Two in a row would otherwise share the height equally and cut the longer one.
private struct AtMost: Layout {
    let tall: CGFloat
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let size = subviews[0].sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: proposal.width ?? size.width, height: min(size.height, tall))
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews[0].place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}

/// Fits what is in it, and scrolls only once that is taller than the limit.
struct Fitted<Content: View>: View {
    let tall: CGFloat
    @ViewBuilder var content: Content
    var body: some View {
        AtMost(tall: tall) {
            ViewThatFits(in: .vertical) {
                content.fixedSize(horizontal: false, vertical: true)
                // What fits can look like all there is, which matters most in a warning.
                VStack(alignment: .leading, spacing: 6) {
                    // Fades out, so no line is cut through its letters. The room below lets the last one scroll clear of that.
                    ScrollView { content.frame(maxWidth: .infinity, alignment: .leading).padding(.bottom, 20) }
                        .mask { VStack(spacing: 0) { Color.black; LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 20) } }
                    Text("Scroll for the rest").font(.small).foregroundStyle(Color.soft)
                }
            }
        }
    }
}

/// A line across the window that you should not miss.
struct Notice<Content: View>: View {
    @ViewBuilder var content: Content
    var body: some View {
        HStack(spacing: 14) { content }.font(.small).frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16).padding(.vertical, 8).background(Color.gold.opacity(0.18))
    }
}

struct Bullets: View {
    let items: [String]
    /// For steps that have to be done in order.
    var numbered = false
    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach(Array(items.enumerated()), id: \.offset) { n, i in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if numbered { Text("\(n + 1).").fontWeight(.semibold).monospacedDigit().foregroundStyle(Color.teal).frame(width: 16, alignment: .leading) } else { Text("•") }
                    Text(i).fixedSize(horizontal: false, vertical: true)
                }.font(.main)
            }
        }
    }
}

extension ClipKind {
    var symbol: String {
        switch self {
        case .text: "text.alignleft"
        case .link: "link"
        case .image: "photo"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .secret: "lock.fill"
        }
    }
    var name: String {
        switch self {
        case .text: "Text"
        case .link: "Link"
        case .image: "Picture"
        case .code: "Code"
        case .secret: "Secret"
        }
    }
}

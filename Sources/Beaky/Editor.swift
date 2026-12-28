import AppKit
import SwiftUI

/// Changes the text in the box from a button, in a way that Command Z takes back.
@MainActor
final class Editor: ObservableObject {
    fileprivate(set) weak var view: PlainTextView?

    /// Only what is selected, or everything when nothing is.
    func change(all: Bool = false, _ how: (String) -> String) {
        guard let view else { return }
        let picked = view.selectedRange(), part = !all && picked.length > 0
        let range = part ? picked : NSRange(location: 0, length: (view.string as NSString).length)
        let old = (view.string as NSString).substring(with: range), new = how(old)
        guard new != old else { return }
        view.breakUndoCoalescing()
        guard view.shouldChangeText(in: range, replacementString: new) else { return }
        view.textStorage?.replaceCharacters(in: range, with: new)
        view.didChangeText()
        view.breakUndoCoalescing()
        view.setSelectedRange(NSRange(location: range.location, length: part ? (new as NSString).length : 0))
        view.scrollRangeToVisible(view.selectedRange())
    }

    /// Selects the character at a place, so you can see what is meant.
    func show(_ at: Int) {
        guard let view else { return }
        let text = view.string as NSString
        // The end has no character, so the last one stands for it.
        let range = text.length == 0 ? NSRange() : text.rangeOfComposedCharacterSequence(at: min(at, text.length - 1))
        view.window?.makeFirstResponder(view)
        view.setSelectedRange(range)
        view.scrollRangeToVisible(range)
    }
}

/// A text box for more than one line. SwiftUI's own would turn straight quotes curly, which breaks JSON and commands, and a button's
/// change could not be undone in it.
struct EditorView: NSViewRepresentable {
    @Binding var text: String
    let editor: Editor
    /// Code gets letters of one width, and no red lines under its names.
    let isCode: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSScrollView {
        let view = PlainTextView.make()
        view.delegate = context.coordinator
        view.font = isCode ? .monospacedSystemFont(ofSize: 13, weight: .regular) : .systemFont(ofSize: 14)
        view.isContinuousSpellCheckingEnabled = !isCode
        view.string = text
        view.setSelectedRange(NSRange())
        view.setAccessibilityLabel("The copy")
        editor.view = view

        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.documentView = view
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.typed = { text = $0 }
        guard let view = scroll.documentView as? PlainTextView else { return }
        if view.string != text { view.string = text; view.changes.removeAllActions() }
    }

    @MainActor final class Coordinator: NSObject, NSTextViewDelegate {
        var typed: (String) -> Void = { _ in }
        func textDidChange(_ n: Notification) { if let view = n.object as? NSTextView { typed(view.string) } }
    }
}

/// Keeps what you type exactly as you type it, and on this Mac.
final class PlainTextView: NSTextView {
    /// Its own, so nothing is left behind for the next copy you edit.
    let changes = UndoManager()
    override var undoManager: UndoManager? { changes }

    override init(frame: NSRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        setUp()
    }

    static func make() -> PlainTextView {
        let frame = NSRect(x: 0, y: 0, width: 300, height: 100)
        let box = NSTextContainer(size: NSSize(width: frame.width, height: .greatestFiniteMagnitude))
        let layout = NSLayoutManager(), storage = NSTextStorage()
        layout.addTextContainer(box)
        storage.addLayoutManager(layout)
        let view = PlainTextView(frame: frame, textContainer: box)
        view.kept = storage
        return view
    }
    /// A view that is put together by hand doesn't hold on to its text by itself.
    private var kept: NSTextStorage?

    required init?(coder: NSCoder) { nil }

    private func setUp() {
        isRichText = false
        importsGraphics = false
        allowsUndo = true
        isAutomaticQuoteSubstitutionEnabled = false
        isAutomaticDashSubstitutionEnabled = false
        isAutomaticTextReplacementEnabled = false
        isAutomaticSpellingCorrectionEnabled = false
        isAutomaticDataDetectionEnabled = false
        isAutomaticLinkDetectionEnabled = false
        isAutomaticTextCompletionEnabled = false
        isGrammarCheckingEnabled = false
        // Apple's Writing Tools can send text to a server.
        if #available(macOS 15.0, *) { writingToolsBehavior = .none }
        textColor = NSColor(Color.ink)
        insertionPointColor = NSColor(Color.ink)
        backgroundColor = .white
        textContainerInset = NSSize(width: 7, height: 9)
        isVerticallyResizable = true
        isHorizontallyResizable = false
        autoresizingMask = [.width]
        minSize = .zero
        maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        textContainer?.widthTracksTextView = true
    }

    /// macOS scrolls only as far as the words, which leaves the first line against the edge of the box.
    override func scrollToVisible(_ rect: NSRect) -> Bool {
        super.scrollToVisible(rect.minY <= textContainerInset.height ? rect.offsetBy(dx: 0, dy: -rect.minY) : rect)
    }

    override var mouseDownCanMoveWindow: Bool { false }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            window?.makeFirstResponder(self)
        }
    }

    // The Edit menu's Undo and Redo.
    @objc func undo(_ sender: Any?) { changes.undo() }
    @objc func redo(_ sender: Any?) { changes.redo() }

    /// macOS adds things that send the words somewhere, such as a web search. Only fixing a word and the usual editing stay.
    override func menu(for event: NSEvent) -> NSMenu? {
        guard let menu = super.menu(for: event) else { return nil }
        menu.allowsContextMenuPlugIns = false
        for item in menu.items where !item.isSeparatorItem {
            let action = item.action.map { NSStringFromSelector($0).lowercased() }
            let stays = action.map { ["cut:", "copy:", "paste:"].contains($0) || $0.contains("spelling") } ?? !item.hasSubmenu
            if !stays || item.hasSubmenu { menu.removeItem(item) }
        }
        // No two lines in a row, and none at the ends.
        for (i, item) in menu.items.enumerated().reversed() where item.isSeparatorItem {
            if i == 0 || i == menu.items.count - 1 || menu.items[i - 1].isSeparatorItem { menu.removeItem(item) }
        }
        return menu
    }
}

import AppKit
import SwiftUI

/// Opens a menu on one of Beaky's screens for `Flows`, without showing anything, and reads what macOS made of it.
/// A menu can look right in the code and still come out gray.
@MainActor
final class MenuReader {
    private let window: NSWindow
    private let redraw: () -> Void

    /// `redraw` changes something that the screen shows, since SwiftUI only fills a menu when it draws.
    init(_ screen: some View, redraw: @escaping () -> Void) {
        _ = NSApplication.shared
        let host = NSHostingView(rootView: screen)
        window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        self.redraw = redraw
        wait()
    }

    /// The menu whose button says `title`, filled as if you had just clicked it.
    func open(_ title: String) -> NSMenu? {
        // A click just before this may have changed the button's title, which SwiftUI only draws later.
        wait()
        guard let menu = buttons(in: window.contentView).first(where: { $0.title == title })?.menu else { return nil }
        menu.delegate?.menuWillOpen?(menu)
        wait()
        redraw()
        wait()
        return menu
    }

    /// Lets go of the screen. Otherwise it would go on looking at a made-up Mac that is gone, and crash the next flow.
    func close() {
        window.contentView = nil
        window.close()
        wait()
    }

    /// What the menu's items say, without the button's own title.
    static func items(_ menu: NSMenu?, named names: [String]) -> [NSMenuItem] { names.compactMap { n in menu?.items.first { $0.title == n } } }

    private func wait() { RunLoop.main.run(until: Date() + 0.3) }

    private func buttons(in view: NSView?) -> [NSPopUpButton] {
        guard let view else { return [] }
        return ((view as? NSPopUpButton).map { [$0] } ?? []) + view.subviews.flatMap { buttons(in: $0) }
    }
}

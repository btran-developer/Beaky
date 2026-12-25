import AppKit
import BeakyCore

/// Drags a made-up picture from another app's window onto Beaky with the real pointer, the way a person would.
/// Quit Beaky, open one copy with `--dropsource` and then one with `--droptest`. It moves the pointer for about ten seconds.
@MainActor
enum DropTest {
    private static var spot: NSRect {
        let area = NSScreen.screens[0].visibleFrame
        return NSRect(x: area.minX + 60, y: area.minY + 60, width: 200, height: 200)
    }

    /// A small window that holds a picture to drag, for 40 seconds.
    static func source() -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.regular)
        let window = NSWindow(contentRect: spot, styleMask: [.titled], backing: .buffered, defer: false)
        window.title = "Drop test"
        window.contentView = Draggable(frame: NSRect(origin: .zero, size: spot.size))
        window.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + 40) { exit(0) }
        withExtendedLifetime(window) { app.run() }
        exit(0)
    }

    static func run() -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let state = AppState(vault: Vault(folder: FileManager.default.temporaryDirectory.appendingPathComponent("beaky-drop-test"), key: nil))
        let delegate = AppDelegate(state: state)
        app.delegate = delegate
        Task {
            guard Paster.allowed else { print("macOS does not let this copy move the pointer"); exit(1) }
            try? await Task.sleep(for: .seconds(1))
            var failed = false
            for clickFirst in [true, false] {
                let got = await drag(to: delegate, clickFirst: clickFirst)
                print("\(got ? "PASS" : "FAIL")  \(clickFirst ? "Click the picture, then drag it" : "Drag it straight away")")
                failed = failed || !got
                if delegate.panel.isVisible { delegate.panel.orderOut(nil) }
                try? await Task.sleep(for: .seconds(1))
            }
            exit(failed ? 1 : 0)
        }
        withExtendedLifetime(delegate) { app.run() }
        exit(0)
    }

    private static func drag(to beaky: AppDelegate, clickFirst: Bool) async -> Bool {
        let area = NSScreen.screens[0].visibleFrame
        let from = NSPoint(x: spot.midX, y: spot.midY)
        var landed = false
        beaky.onDropTested = { landed = true }
        await move(.mouseMoved, from: from, to: NSPoint(x: area.midX, y: area.midY))
        beaky.toggle()
        try? await Task.sleep(for: .seconds(0.5))
        print("open: \(beaky.panel.isVisible), has the keyboard: \(beaky.panel.isKeyWindow)")
        await move(.mouseMoved, from: NSPoint(x: area.midX, y: area.midY), to: from)
        if clickFirst {
            post(.leftMouseDown, from); post(.leftMouseUp, from)
            try? await Task.sleep(for: .seconds(1))
            print("after a click elsewhere, open: \(beaky.panel.isVisible)")
        }
        post(.leftMouseDown, from)
        try? await Task.sleep(for: .seconds(0.3))
        let near = NSPoint(x: from.x + 60, y: from.y + 40)
        await move(.leftMouseDragged, from: from, to: near)
        try? await Task.sleep(for: .seconds(0.6))
        print("while dragging, open: \(beaky.panel.isVisible)")
        let target = NSPoint(x: beaky.panel.frame.midX, y: beaky.panel.frame.midY)
        await move(.leftMouseDragged, from: near, to: target)
        try? await Task.sleep(for: .seconds(0.4))
        post(.leftMouseUp, target)
        try? await Task.sleep(for: .seconds(1.5))
        print("after the drop, open: \(beaky.panel.isVisible)")
        return landed
    }

    private static func move(_ type: CGEventType, from a: NSPoint, to b: NSPoint) async {
        for i in 1...25 {
            let t = CGFloat(i) / 25
            post(type, NSPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t))
            try? await Task.sleep(for: .milliseconds(16))
        }
    }

    private static func post(_ type: CGEventType, _ p: NSPoint) {
        let flipped = CGPoint(x: p.x, y: NSScreen.screens[0].frame.height - p.y)
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: flipped, mouseButton: .left)?.post(tap: .cghidEventTap)
    }
}

private final class Draggable: NSView, NSDraggingSource {
    private let picture = NSImage(size: NSSize(width: 120, height: 80), flipped: false) { NSColor.systemOrange.setFill(); $0.fill(); return true }
    private var started = false

    override func draw(_ dirty: NSRect) { picture.draw(in: bounds.insetBy(dx: 30, dy: 50)) }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { started = false }
    override func mouseDragged(with event: NSEvent) {
        guard !started, let tiff = picture.tiffRepresentation, let png = NSBitmapImageRep(data: tiff)?.representation(using: .png, properties: [:]) else { return }
        started = true
        let board = NSPasteboardItem()
        board.setData(png, forType: .png)
        let item = NSDraggingItem(pasteboardWriter: board)
        item.setDraggingFrame(bounds.insetBy(dx: 30, dy: 50), contents: picture)
        beginDraggingSession(with: [item], event: event, source: self)
    }
    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .copy }
}

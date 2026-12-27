import Foundation

/// A display: all of it, the part without the menu bar and Dock, and where its notch is. Up is larger y, as in AppKit.
public struct Display: Equatable, Sendable {
    public let frame: CGRect, area: CGRect
    public let notch: ClosedRange<CGFloat>?
    public init(frame: CGRect, area: CGRect, notch: ClosedRange<CGFloat>? = nil) { (self.frame, self.area, self.notch) = (frame, area, notch) }
    public static func == (a: Display, b: Display) -> Bool { a.frame.same(as: b.frame) && a.area.same(as: b.area) && a.notch == b.notch }
}

/// Where Beaky's messages go.
public enum Placement {
    /// The display you are looking at: the one with most of the window you are typing in. The pointer may rest on another one,
    /// so it only counts when no such window is known.
    public static func display(typingIn window: CGRect?, pointer: CGPoint, of all: [Display]) -> Display? {
        func shared(_ d: Display) -> CGFloat { window?.shared(with: d.frame) ?? 0 }
        if let most = all.max(by: { shared($0) < shared($1) }), shared(most) > 0 { return most }
        return all.first { $0.frame.contains(pointer) } ?? all.first
    }

    /// The window you are typing in, from those of the app in front, front to back. In full screen the title bar is a window of its own,
    /// parked right above the display, so it stands for the one below it.
    public static func inUse(_ windows: [CGRect]) -> CGRect? {
        guard let first = windows.first, first.height < 150 else { return windows.first }
        return windows.first { $0.maxY == first.minY && $0.minX == first.minX && $0.width == first.width && $0.height > first.height } ?? first
    }

    /// The lower left corner of the speech bubble. Beaky hangs right under its icon when that can be seen on this display,
    /// and otherwise at the top right, where the Mac's own notifications are. `beaky` is how far Beaky is from the right side.
    public static func bubble(_ size: CGSize, beaky: CGFloat, icon: CGRect?, on d: Display) -> CGPoint {
        let right = d.area.maxX - size.width
        guard let icon, seen(icon, on: d) else { return CGPoint(x: right, y: d.area.maxY - size.height) }
        return CGPoint(x: min(max(icon.midX - size.width + beaky, d.area.minX), right), y: d.area.maxY - size.height)
    }

    /// False behind the notch, in a menu bar that is hidden, and on another display.
    static func seen(_ icon: CGRect, on d: Display) -> Bool {
        guard icon.width > 0, d.frame.contains(icon), icon.minY >= d.area.maxY - 1 else { return false }
        guard let notch = d.notch else { return true }
        return icon.maxX <= notch.lowerBound || icon.minX >= notch.upperBound
    }

    /// The lower left corner of a note just below the pointer, moved as little as it takes to be seen whole.
    public static func note(_ size: CGSize, pointer: CGPoint, of all: [Display]) -> CGPoint {
        let at = CGPoint(x: pointer.x + 12, y: pointer.y - size.height - 12)
        guard let area = (all.first { $0.frame.contains(pointer) } ?? all.first)?.area else { return at }
        return CGPoint(x: min(max(at.x, area.minX + 4), area.maxX - size.width - 4), y: min(max(at.y, area.minY + 4), area.maxY - size.height - 4))
    }
}

/// Foundation brings these along on Linux, but not with every macOS SDK, and nothing from macOS goes in here.
private extension CGRect {
    var width: CGFloat { size.width }
    var height: CGFloat { size.height }
    var minX: CGFloat { origin.x }
    var midX: CGFloat { origin.x + size.width / 2 }
    var maxX: CGFloat { origin.x + size.width }
    var minY: CGFloat { origin.y }
    var maxY: CGFloat { origin.y + size.height }
    func contains(_ p: CGPoint) -> Bool { p.x >= minX && p.x < maxX && p.y >= minY && p.y < maxY }
    func contains(_ r: CGRect) -> Bool { r.minX >= minX && r.maxX <= maxX && r.minY >= minY && r.maxY <= maxY }
    func same(as r: CGRect) -> Bool { minX == r.minX && minY == r.minY && width == r.width && height == r.height }
    /// How much of the two is the same.
    func shared(with r: CGRect) -> CGFloat { max(0, min(maxX, r.maxX) - max(minX, r.minX)) * max(0, min(maxY, r.maxY) - max(minY, r.minY)) }
}

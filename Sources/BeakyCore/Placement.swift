import Foundation

/// A display: all of it, the part without the menu bar and Dock, and where its notch is. Up is larger y, as in AppKit.
public struct Display: Equatable, Sendable {
    public let frame: CGRect, area: CGRect
    public let notch: ClosedRange<CGFloat>?
    public init(frame: CGRect, area: CGRect, notch: ClosedRange<CGFloat>? = nil) { (self.frame, self.area, self.notch) = (frame, area, notch) }
}

/// Where Beaky's messages go.
public enum Placement {
    /// The display you are looking at: the one with most of the window you are typing in. The pointer may rest on another one,
    /// so it only counts when no such window is known.
    public static func display(typingIn window: CGRect?, pointer: CGPoint, of all: [Display]) -> Display? {
        func shared(_ d: Display) -> CGFloat {
            guard let window, window.intersects(d.frame) else { return 0 }
            let both = window.intersection(d.frame)
            return both.width * both.height
        }
        if let most = all.max(by: { shared($0) < shared($1) }), shared(most) > 0 { return most }
        return all.first { $0.frame.contains(pointer) } ?? all.first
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

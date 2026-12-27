import Foundation

/// Beaky's window: closed, on screen while you work in another app, or the one that has the keyboard.
public enum BeakyWindow: Sendable { case closed, open, inUse }

/// Where a message shows. It belongs where you are, so that it never seems to come from nowhere.
public enum MessagePlace: Sendable {
    /// At the bottom of Beaky's window.
    case window
    /// A small note beside the pointer.
    case pointer
    /// Beaky itself, with a speech bubble under the menu bar.
    case bubble

    /// An answer to something you did in Beaky, such as "1 copy forgotten" with its Undo. When the window closed to do it, as for a paste,
    /// you are back in the other app and so is the answer.
    public static func reply(_ window: BeakyWindow) -> MessagePlace { window == .closed ? .pointer : .window }

    /// Something that happened by itself. A window that is only open can be anywhere, so the news comes to where you work.
    public static func news(_ window: BeakyWindow, quiet: Bool) -> MessagePlace { window == .inUse ? .window : quiet ? .pointer : .bubble }
}

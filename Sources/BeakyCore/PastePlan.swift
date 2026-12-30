import Foundation

/// What pasting a copy should do, decided before anything reaches the clipboard.
public enum PastePlan: Equatable, Sendable {
    /// Goes out once, marked private, and is then forgotten.
    case secret
    case picture(file: String?)
    /// Stops and asks first.
    case careful(String, Risk)
    /// Cleaned by itself, because you said yes to that habit.
    case cleaned(String)
    /// `wasMessy` means there was something to clean and you left it, which counts against a habit.
    case asCopied(String, rtf: Data?, wasMessy: Bool)

    /// `restored` is the text with its real details back, if it was an AI's answer.
    public init(for clip: Clip, restored: String? = nil, trusted: Set<String> = [], alwaysClean: Bool = false) {
        switch clip.kind {
        case .secret:
            // A key in a command says nothing about what the command does.
            if let risk = PasteGuard.check(clip.text), !trusted.contains(clip.text) { self = .careful(clip.text, risk) } else { self = .secret }
        case .image: self = .picture(file: clip.imageFile)
        default:
            let text = restored ?? clip.text
            if let risk = PasteGuard.check(text), !trusted.contains(text) { self = .careful(text, risk); return }
            // Styled text belongs to the stand-ins, so an answer goes out plain.
            if restored != nil { self = .asCopied(text, rtf: nil, wasMessy: false); return }
            let clean = CleanPaste.clean(text)
            self = alwaysClean ? .cleaned(clean.text) : .asCopied(text, rtf: clip.rtf, wasMessy: clip.rtf != nil || !clean.changes.isEmpty)
        }
    }
}

import Foundation

/// A copy that you are fixing. The copy itself stays as it is until you save.
public struct Draft: Equatable, Sendable {
    /// Longer copies would make typing slow.
    public static let longest = 200_000

    public enum Refusal: Equatable, Sendable { case secret, picture, tooLong }

    public let clip: Clip
    public var text: String

    public init(_ clip: Clip, text: String? = nil) { self.clip = clip; self.text = text ?? clip.text }

    /// Why a copy can't be fixed here. Nil when it can.
    public static func refusal(for clip: Clip) -> Refusal? {
        switch clip.kind {
        case .secret: .secret
        case .image: .picture
        default: clip.text.utf16.count > longest ? .tooLong : nil
        }
    }

    public var changed: Bool { text != clip.text }
    public var isEmpty: Bool { text.trimmed.isEmpty }

    /// What it looks like now, if that must not be kept. You said that this copy was no secret, and that holds for the fixed one.
    public var secretLabel: String? { clip.notSecret == true ? nil : SecretDetector.label(for: text) }

    /// The fixed text as a copy of its own, which leaves the first one alone. Styled text belongs to the old words.
    public func asCopy(at now: Date = Date()) -> Clip {
        let label = secretLabel
        var c = Clip(kind: label == nil ? Classifier.kind(of: text) : .secret, text: text, source: clip.source, copiedAt: now, secretLabel: label)
        c.notSecret = clip.notSecret
        return c
    }
}

extension History {
    /// Changes a copy in place. It keeps its name, its pin and its place in time. Gives back what to bring back with Undo,
    /// which can be two copies when another one already had the new words. Nil when the copy is gone or a secret.
    public mutating func fix(_ draft: Draft) -> [Clip]? {
        guard let old = clips.first(where: { $0.id == draft.clip.id }), old.kind != .secret, draft.secretLabel == nil else { return nil }
        let twin = clips.first { $0.id != old.id && $0.kind != .image && $0.text == draft.text }
        // Its twin is a secret, so these words must not be kept either.
        if twin?.kind == .secret { return nil }
        var c = old
        (c.text, c.kind, c.rtf) = (draft.text, Classifier.kind(of: draft.text), nil)
        c.pinned = old.pinned || twin?.pinned == true
        c.name = old.name ?? twin?.name
        forget(Set([old.id, twin?.id].compactMap { $0 }))
        restore(c)
        return [old, twin].compactMap { $0 }
    }

    /// Undoes `fix`. False when the copy is gone or was called a secret since.
    public mutating func unfix(_ before: [Clip]) -> Bool {
        guard let id = before.first?.id, let now = clips.first(where: { $0.id == id }), now.kind != .secret else { return false }
        forget([id])
        before.forEach { restore($0) }
        return true
    }
}

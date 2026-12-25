import Foundation

public enum ClipKind: String, Codable, Sendable {
    case text, link, image, code, secret
}

public struct Clip: Identifiable, Codable, Equatable, Sendable {
    public var id = UUID()
    public var kind: ClipKind
    /// The copied text. For an image, the words found inside it.
    public var text: String
    public var rtf: Data?
    /// Name of the encrypted file that holds the picture.
    public var imageFile: String?
    public var source: String?
    public var copiedAt: Date
    public var pasteCount = 0
    public var pinned = false
    /// What a secret looks like, such as "access key". Never the secret itself.
    public var secretLabel: String?

    public init(kind: ClipKind, text: String, rtf: Data? = nil, imageFile: String? = nil,
                source: String? = nil, copiedAt: Date = Date(), secretLabel: String? = nil) {
        self.kind = kind
        self.text = text
        self.rtf = rtf
        self.imageFile = imageFile
        self.source = source
        self.copiedAt = copiedAt
        self.secretLabel = secretLabel
    }

    /// Safe to show on screen: a secret's contents never appear here.
    public var title: String {
        switch kind {
        case .secret:
            return "Hidden \(secretLabel ?? "secret")"
        case .image:
            let words = text.split(whereSeparator: \.isWhitespace).prefix(12).joined(separator: " ")
            return words.isEmpty ? "Picture" : "Picture: \(words)"
        default:
            let line = text.trimmed.split(whereSeparator: \.isNewline).first.map(String.init) ?? "Blank space"
            return String(line.trimmed.prefix(200))
        }
    }
}

public enum Classifier {
    static let link = Pattern(#"^(https?://|www\.)\S+$"#, [.caseInsensitive])
    static let codeHints = [
        Pattern(#"^\s*(\$ |sudo |git |npm |npx |yarn |pnpm |brew |docker |kubectl |cd |ls |curl |wget |pip3? |python3? |swift |cargo |ssh |chmod |export )\S"#, [.anchorsMatchLines]),
        Pattern(#"^\s*(func|def|class|struct|enum|import|from|const|let|var|public|private|return|if|for|while|#include|SELECT|INSERT|UPDATE)\b.*[(){};:=]"#, [.anchorsMatchLines]),
        Pattern(#"[;{}]\s*$"#, [.anchorsMatchLines]),
        Pattern(#"=>|->|===|!==|&&|\|\||</\w+>"#),
    ]

    public static func kind(of text: String) -> ClipKind {
        let t = text.trimmed
        if link.matches(t) { return .link }
        if codeHints[0].matches(t) || codeHints[1].matches(t) { return .code }
        return codeHints[2].matches(t) && codeHints[3].matches(t) ? .code : .text
    }
}

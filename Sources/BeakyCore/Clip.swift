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
    /// You said this is not a secret, so copying it again must not make it one.
    public var notSecret: Bool?
    /// What you call it, so a copy you keep is quick to find. Set it through `History.setName`.
    public var name: String?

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

    /// Fields added after version 1 must be optional or have a fallback here. Without one, a new version could not read
    /// the history an older version saved. `SavedDataTests` holds such a file.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        kind = try c.decode(ClipKind.self, forKey: .kind)
        text = try c.decode(String.self, forKey: .text)
        copiedAt = try c.decode(Date.self, forKey: .copiedAt)
        rtf = try c.decodeIfPresent(Data.self, forKey: .rtf)
        imageFile = try c.decodeIfPresent(String.self, forKey: .imageFile)
        source = try c.decodeIfPresent(String.self, forKey: .source)
        pasteCount = try c.decodeIfPresent(Int.self, forKey: .pasteCount) ?? 0
        pinned = try c.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        secretLabel = try c.decodeIfPresent(String.self, forKey: .secretLabel)
        notSecret = try c.decodeIfPresent(Bool.self, forKey: .notSecret)
        name = try c.decodeIfPresent(String.self, forKey: .name)
    }

    /// The most letters in a name. The list always shows all of it, on more lines if it has to.
    public static let longestName = 60

    /// A name as it is kept: on one line, not too long, and nil when nothing is left of it.
    public static func name(from typed: String) -> String? {
        let line = typed.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return line.isEmpty ? nil : String(line.prefix(longestName)).trimmed
    }

    /// What it goes by on screen: the name you gave it, or else how it starts.
    public var heading: String { kind == .secret ? title : name ?? title }

    /// Safe to show on screen: a secret's contents never appear here.
    public var title: String {
        switch kind {
        case .secret:
            return "Hidden \(secretLabel ?? "secret")"
        case .image:
            let words = text.split(maxSplits: 12, whereSeparator: \.isWhitespace).prefix(12).joined(separator: " ")
            return words.isEmpty ? "Picture" : "Picture: \(words)"
        default:
            // Only its start is read. The list asks at every drawing, and a copy can be very long.
            let start = String(text.drop(while: \.isWhitespace).prefix(1_000)).trimmed
            let line = start.split(whereSeparator: \.isNewline).first.map { String($0).trimmed } ?? "Blank space"
            // Every link would spend its first letters on the same thing. One without the s keeps them, as that is worth knowing.
            let https = "https://"
            let shown = kind == .link && line.lowercased().hasPrefix(https) ? String(line.dropFirst(https.count)) : line
            return String(shown.prefix(200))
        }
    }
}

public enum Classifier {
    static let link = Pattern(#"^(https?://|www\.)\S+$"#, [.caseInsensitive])
    // `^\s*` would also match line breaks, and start over at each of a thousand empty lines.
    static let codeHints = [
        Pattern(#"^[^\S\r\n]*(\$ |sudo |git |npm |npx |yarn |pnpm |brew |docker |kubectl |cd |ls |curl |wget |pip3? |python3? |swift |cargo |ssh |chmod |export )\S"#, [.anchorsMatchLines]),
        Pattern(#"^[^\S\r\n]*(func|def|class|struct|enum|import|from|const|let|var|public|private|return|if|for|while|#include|SELECT|INSERT|UPDATE)\b.*[(){};:=]"#, [.anchorsMatchLines]),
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

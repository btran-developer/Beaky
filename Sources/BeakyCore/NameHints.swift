import Foundation

/// Finds names in greetings and sign-offs, which general language tools often miss.
public enum NameHints {
    static let name = #"(\p{Lu}[\p{L}'’-]+(?:\h+\p{Lu}[\p{L}'’-]+){0,2})"#
    static let greeting = Pattern(#"(?:^|[.!?\n]\h*)(?i:hi|hello|hey|dear|good\h(?:morning|afternoon|evening))\h+"# + name + #"(?=\h*(?:[,!.:\n–—-]|$))"#, [.anchorsMatchLines])
    static let signOff = Pattern(#"(?:^|[.!?]\h+)(?i:many\hthanks|thanks|thank\hyou|best|best\hwishes|cheers|sincerely|yours|yours\hsincerely|yours\htruly|(?:kind\h|best\h|warm\h)?regards)\h*[,!.–—-]?\h*\n?\h*"# + name + #"\h*(?=\n|$)"#, [.anchorsMatchLines])
    static let notNames: Set<String> = [
        "all", "team", "everyone", "everybody", "folks", "there", "both", "sir", "madam", "friends", "customer",
        "again", "so", "very", "for", "you", "regards", "wishes", "sincerely", "hiring", "support",
    ]

    public static func names(in text: String) -> [String] {
        (greeting.ranges(in: text, group: 1) + signOff.ranges(in: text, group: 1))
            .map { String(text[$0]).singleSpaced }
            .filter { n in !n.lowercased().split(whereSeparator: \.isWhitespace).contains { notNames.contains(String($0)) } }
    }
}

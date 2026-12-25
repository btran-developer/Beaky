import Foundation

/// Finds names in greetings and sign-offs, which general language tools often miss.
public enum NameHints {
    static let name = #"(\p{Lu}[\p{L}'’-]+(?:[ \t]+\p{Lu}[\p{L}'’-]+){0,2})"#
    static let greeting = Pattern(#"(?:^|[.!?\n][ \t]*)(?i:hi|hello|hey|dear|good (?:morning|afternoon|evening))[ \t]+"# + name + #"(?=[ \t]*(?:[,!.:\n–—-]|$))"#, [.anchorsMatchLines])
    static let signOff = Pattern(#"(?:^|[.!?][ \t]+)(?i:many thanks|thanks|thank you|best|best wishes|cheers|sincerely|yours|yours sincerely|yours truly|(?:kind |best |warm )?regards)[ \t]*[,!.–—-]?[ \t]*\n?[ \t]*"# + name + #"[ \t]*(?=\n|$)"#, [.anchorsMatchLines])
    static let notNames: Set<String> = [
        "all", "team", "everyone", "everybody", "folks", "there", "both", "sir", "madam", "friends", "customer",
        "again", "so", "very", "for", "you", "regards", "wishes", "sincerely", "hiring", "support",
    ]

    public static func names(in text: String) -> [String] {
        (greeting.ranges(in: text, group: 1) + signOff.ranges(in: text, group: 1))
            .map { String(text[$0]) }
            .filter { n in !n.lowercased().split(whereSeparator: \.isWhitespace).contains { notNames.contains(String($0)) } }
    }
}

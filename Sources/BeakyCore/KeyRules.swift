import Foundation

/// Who gets a key that means something both in a text box and to Beaky. While you type, keys belong to the text, as in every Mac app.
public enum KeyRules {
    public enum Goes: Equatable, Sendable {
        /// Beaky does it.
        case beaky
        /// The text box gets it.
        case text
        /// Nobody does, because the key is only being held down.
        case nobody
    }

    /// Command Delete takes away what you typed in the search box. With nothing in it, it forgets the copy, one for each press.
    public static func commandDelete(search: String, held: Bool) -> Goes { !search.isEmpty ? .text : held ? .nobody : .beaky }

    /// Command Z undoes whatever you did last: typing, or something with a copy.
    public static func commandZ(typedLast: Bool, held: Bool) -> Goes { typedLast ? .text : held ? .nobody : .beaky }
}

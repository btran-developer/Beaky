import Foundation

/// Compares what an AI wrote with the copy it came from, because a wrong or missing fact in tidy text is easy to miss.
public enum Grounding {
    static let number = Pattern(#"\d+(?:[.,:/]\d+)*"#)
    static let name = Pattern(#"(?<![.!?:]\s)(?<=[^\S\n])\p{Lu}[\p{L}'’-]+"#)
    static let time = Pattern(#"(?i)\b(?:\d{1,2}(?::\d{2})?\s?[ap]m|\d{1,2}:\d{2}|noon|midnight|(?:mon|tues|wednes|thurs|fri|satur|sun)day)\b"#)

    static func numbers(_ t: String) -> [String] { number.ranges(in: t).map { t[$0].replacingOccurrences(of: ",", with: "") } }
    static func unique(_ all: [String]) -> [String] { var seen = Set<String>(); return all.filter { seen.insert($0.lowercased()).inserted } }

    /// Numbers in the result that the copy does not have.
    public static func strayNumbers(in result: String, from source: String) -> [String] {
        let have = Set(numbers(source))
        return unique(numbers(result).filter { !have.contains($0) })
    }

    /// Facts of the copy that the result dropped: names and numbers, or only days and times.
    public static func leftOut(of result: String, from source: String, timesOnly: Bool) -> [String] {
        let low = result.singleSpaced.lowercased()
        if timesOnly { return unique(time.ranges(in: source).map { String(source[$0]) }).filter { !low.contains($0.singleSpaced.lowercased()) } }
        let have = Set(numbers(result))
        return unique(numbers(source).filter { !have.contains($0) } + name.ranges(in: source).map { String(source[$0]) }.filter { !low.contains($0.lowercased()) })
    }
}

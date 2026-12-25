import Foundation

/// Checks what an AI wrote against the copy it came from, because a wrong number in a neat table is easy to miss.
public enum Grounding {
    static let number = Pattern(#"\d+(?:[.,:/]\d+)*"#)
    static let name = Pattern(#"(?<![.!?\n]\s)(?<=\s)\p{Lu}[\p{L}'’-]+"#)

    static func numbers(_ t: String) -> Set<String> { Set(number.ranges(in: t).map { t[$0].replacingOccurrences(of: ",", with: "") }) }

    /// Numbers in the result that the copy does not have.
    public static func strayNumbers(in result: String, from source: String) -> [String] {
        numbers(result).subtracting(numbers(source)).sorted()
    }

    /// Reads a table written with bars or tabs and returns it with tabs, ready for a spreadsheet.
    /// Nil unless every row has the same cells, each cell is in the copy, and no number or name was dropped.
    public static func table(_ result: String, from source: String) -> String? {
        let lines = result.split(whereSeparator: \.isNewline).map { String($0).trimmingCharacters(in: CharacterSet(charactersIn: " ")) }.filter { !$0.isEmpty && !$0.hasPrefix("```") }
        let bars = lines.filter { $0.contains("|") }.count >= 2
        var rows: [[String]] = []
        for line in lines where line.contains(bars ? "|" : "\t") {
            var cells = line.components(separatedBy: bars ? "|" : "\t").map(\.trimmed)
            if bars, line.hasPrefix("|") { cells.removeFirst() }
            if bars, line.hasSuffix("|") { cells.removeLast() }
            if cells.allSatisfy({ !$0.isEmpty && $0.allSatisfy { "-:".contains($0) } }) { continue } // the line under the headings
            rows.append(cells.map { $0.replacingOccurrences(of: "**", with: "") })
        }
        guard rows.count >= 2, let wide = rows.first?.count, wide >= 2, rows.allSatisfy({ $0.count == wide }) else { return nil }
        let have = source.singleSpaced.lowercased(), body = rows.dropFirst().flatMap { $0 }
        guard body.allSatisfy({ $0.isEmpty || have.contains($0.singleSpaced.lowercased()) }) else { return nil }
        let all = rows.flatMap { $0 }.joined(separator: " "), low = all.lowercased()
        guard numbers(source).isSubset(of: numbers(all)), name.ranges(in: source).allSatisfy({ low.contains(source[$0].lowercased()) }) else { return nil }
        return rows.map { $0.joined(separator: "\t") }.joined(separator: "\n")
    }
}

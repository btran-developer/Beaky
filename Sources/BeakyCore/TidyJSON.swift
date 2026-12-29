import Foundation

/// Sets out JSON with one thing on each line. Only the space between things changes: names, numbers, texts and their order stay
/// exactly as they were. Swift's own JSON tools would change the order and rewrite long numbers.
public enum TidyJSON {
    /// What is wrong, and where. `at` counts the way a text view does.
    public struct Fault: Error, Equatable, Sendable {
        public let line: Int, at: Int, words: String
    }

    static let deepest = 200

    /// Worth offering: it starts the way JSON does.
    public static func fits(_ text: String) -> Bool {
        guard let first = text.first(where: { !$0.isWhitespace }) else { return false }
        return first == "{" || first == "["
    }

    public static func tidy(_ text: String) -> Result<String, Fault> {
        var reader = Reader(text)
        do {
            try reader.value(0)
            reader.skipSpace()
            if reader.i < reader.t.count { throw reader.fault("Something comes after the end") }
            return .success(String(decoding: reader.out, as: UTF16.self))
        } catch let fault as Fault {
            return .failure(fault)
        } catch {
            return .failure(reader.fault("This is not JSON"))
        }
    }

    private struct Reader {
        let t: [UInt16]
        var i = 0, out: [UInt16] = []

        init(_ text: String) { t = Array(text.utf16) }

        func fault(_ words: String, at place: Int? = nil) -> Fault {
            let at = min(place ?? i, t.count)
            // A Windows line break counts once.
            let breaks = t[..<at].indices.filter { t[$0] == 10 || t[$0] == 13 && !($0 + 1 < t.count && t[$0 + 1] == 10) }.count
            return Fault(line: breaks + 1, at: at, words: words)
        }

        private func has(_ c: Unicode.Scalar) -> Bool { i < t.count && t[i] == UInt16(c.value) }
        private var digit: Bool { i < t.count && (48...57).contains(t[i]) }
        private mutating func take() { out.append(t[i]); i += 1 }
        private mutating func newLine(_ depth: Int) { out.append(10); out += Array(repeating: 32, count: depth * 2) }

        /// Also the invisible kinds that web pages leave in a copy.
        mutating func skipSpace() {
            while i < t.count, [32, 9, 10, 13, 0xA0, 0x200B, 0xFEFF].contains(t[i]) { i += 1 }
        }

        mutating func value(_ depth: Int) throws {
            skipSpace()
            if depth > TidyJSON.deepest { throw fault("Too many things inside each other") }
            if has("{") { return try group("}", depth) { r in
                try r.name()
                r.skipSpace()
                guard r.has(":") else { throw r.fault("A colon is missing here") }
                r.take()
                r.out.append(32)
                try r.value(depth + 1)
            } }
            if has("[") { return try group("]", depth) { try $0.value(depth + 1) } }
            if has("\"") { return try string() }
            if has("-") || digit { return try number() }
            for word in ["true", "false", "null"] where t[i...].starts(with: word.utf16) {
                i += word.utf16.count
                out += Array(word.utf16)
                return
            }
            try noOtherQuotes()
            throw fault(i < t.count ? "A value should be here" : "The end is missing")
        }

        private mutating func group(_ end: Unicode.Scalar, _ depth: Int, _ item: (inout Reader) throws -> Void) throws {
            take()
            skipSpace()
            if has(end) { return take() }
            while true {
                newLine(depth + 1)
                try item(&self)
                skipSpace()
                if has(end) { newLine(depth); return take() }
                guard has(",") else { throw fault(i < t.count ? "A comma or \(end) is missing here" : "The end is missing") }
                let comma = i
                take()
                skipSpace()
                if has(end) { throw fault("This comma is one too many", at: comma) }
            }
        }

        private mutating func name() throws {
            skipSpace()
            try noOtherQuotes()
            guard has("\"") else { throw fault(i < t.count ? "A name in double quotes should be here" : "The end is missing") }
            try string()
        }

        private func noOtherQuotes() throws {
            if ["'", "“", "”", "‘", "’"].contains(where: has) { throw fault("JSON needs straight double quotes here") }
        }

        private mutating func string() throws {
            let start = i
            take()
            while i < t.count, !has("\""), t[i] != 10, t[i] != 13 {
                if has("\\") {
                    let slash = i
                    take()
                    guard i < t.count else { break }
                    let isCode = has("u")
                    guard isCode || "\"\\/bfnrt".utf16.contains(t[i]) else { throw fault("This backslash needs another one before it", at: slash) }
                    take()
                    if isCode {
                        for _ in 0..<4 {
                            guard i < t.count, "0123456789abcdefABCDEF".utf16.contains(t[i]) else { throw fault("Four digits should follow this", at: slash) }
                            take()
                        }
                    }
                } else if t[i] < 32 {
                    throw fault("A tab or another control character can’t be inside quotes")
                } else { take() }
            }
            guard has("\"") else { throw fault("The closing quote is missing", at: start) }
            take()
        }

        private mutating func number() throws {
            let start = i
            func wrong() -> Fault { fault("This is not a number JSON knows", at: start) }
            if has("-") { take() }
            guard digit else { throw wrong() }
            if has("0") { take(); if digit { throw wrong() } } else { while digit { take() } }
            if has(".") {
                take()
                guard digit else { throw wrong() }
                while digit { take() }
            }
            if has("e") || has("E") {
                take()
                if has("+") || has("-") { take() }
                guard digit else { throw wrong() }
                while digit { take() }
            }
        }
    }
}

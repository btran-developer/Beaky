import Foundation

public enum ClipFilter: String, CaseIterable, Sendable {
    case all = "All", links = "Links", images = "Images", code = "Code", pinned = "Pinned"
}

/// Everything Beaky remembers. Secrets live here only in memory and never reach `saved`.
public struct History: Sendable {
    public private(set) var clips: [Clip] = []
    public var limit = 500
    public var keepFor: TimeInterval = 30 * 86_400
    public var secretLife: TimeInterval = 60

    public init(clips: [Clip] = []) { self.clips = clips.filter { $0.kind != .secret } }

    /// The only thing that may be written to disk.
    public var saved: [Clip] { clips.filter { $0.kind != .secret } }

    @discardableResult
    public mutating func add(_ clip: Clip) -> Clip {
        var c = clip
        if let i = clips.firstIndex(where: { same($0, clip) }) {
            let old = clips.remove(at: i)
            c.id = old.id
            c.pinned = old.pinned
            c.pasteCount = old.pasteCount
            c.rtf = clip.rtf ?? old.rtf
            c.notSecret = old.notSecret
            c.name = old.name
            // You called it a secret, so copying it again doesn't make it an ordinary copy.
            if old.kind == .secret, c.kind != .secret { (c.kind, c.secretLabel) = (.secret, old.secretLabel) }
            if old.notSecret == true { (c.kind, c.secretLabel) = (old.kind, nil) }
        }
        clips.insert(c, at: 0)
        purge(now: c.copiedAt)
        return c
    }

    private func same(_ a: Clip, _ b: Clip) -> Bool {
        if a.kind == .image || b.kind == .image { return a.imageFile != nil && a.imageFile == b.imageFile }
        return a.text == b.text
    }

    public mutating func purge(now: Date = Date()) {
        clips.removeAll { c in
            let age = now.timeIntervalSince(c.copiedAt)
            return c.kind == .secret ? age >= secretLife : !c.pinned && age >= keepFor
        }
        var room = limit
        clips.removeAll { c in
            if c.pinned { return false }
            room -= 1
            return room < 0
        }
    }

    /// Counts the paste. A secret is forgotten after its first.
    public mutating func pasted(_ id: UUID) {
        guard let i = clips.firstIndex(where: { $0.id == id }) else { return }
        if clips[i].kind == .secret { clips.remove(at: i) } else { clips[i].pasteCount += 1 }
    }

    /// False when the clip is a secret, which can never be kept.
    @discardableResult
    public mutating func setPinned(_ id: UUID, _ on: Bool) -> Bool {
        guard let i = clips.firstIndex(where: { $0.id == id }), clips[i].kind != .secret else { return false }
        clips[i].pinned = on
        return true
    }

    /// Naming a copy keeps it, so it goes in the nest too. Without a name it stays there. False for a secret, or when the copy is gone.
    @discardableResult
    public mutating func setName(_ id: UUID, _ typed: String) -> Bool {
        guard let i = clips.firstIndex(where: { $0.id == id }), clips[i].kind != .secret else { return false }
        clips[i].name = Clip.name(from: typed)
        if clips[i].name != nil { clips[i].pinned = true }
        return true
    }

    public mutating func notSecret(_ id: UUID) {
        guard let i = clips.firstIndex(where: { $0.id == id }), clips[i].kind == .secret else { return }
        clips[i].kind = Classifier.kind(of: clips[i].text)
        clips[i].secretLabel = nil
        clips[i].notSecret = true
    }

    /// You said this is a secret. It gets the same minute as one that Beaky recognized. Nil for a picture or a secret.
    public mutating func markSecret(_ id: UUID, now: Date = Date()) -> Clip? {
        guard let i = clips.firstIndex(where: { $0.id == id }), clips[i].kind != .secret, clips[i].kind != .image else { return nil }
        var c = clips.remove(at: i)
        (c.kind, c.secretLabel, c.notSecret, c.pinned, c.name, c.copiedAt) = (.secret, "secret", nil, false, nil, now)
        clips.insert(c, at: 0)
        return c
    }

    public mutating func setWords(_ id: UUID, _ text: String) {
        guard let i = clips.firstIndex(where: { $0.id == id }), clips[i].kind == .image else { return }
        clips[i].text = text
    }

    public mutating func forget(_ ids: Set<UUID>) { clips.removeAll { ids.contains($0.id) } }

    /// Puts back a copy that was just forgotten, where it was in time.
    public mutating func restore(_ clip: Clip) {
        guard !clips.contains(where: { same($0, clip) }) else { return }
        clips.insert(clip, at: clips.firstIndex { $0.copiedAt <= clip.copiedAt } ?? clips.endIndex)
    }

    /// Copies whose name has all the words come first, since you chose that name to find them by. The rest are newest first.
    public func find(_ query: String, in filter: ClipFilter = .all) -> [Clip] {
        let words = query.lowercased().split(whereSeparator: \.isWhitespace)
        let found = clips.filter { c in
            switch filter {
            case .all: break
            case .links: if c.kind != .link { return false }
            case .images: if c.kind != .image { return false }
            case .code: if c.kind != .code { return false }
            case .pinned: if !c.pinned { return false }
            }
            guard !words.isEmpty else { return true }
            // A secret can be found by its label or app, never by its contents.
            let body = c.kind == .secret ? c.title : c.text
            let hay = "\(c.kind == .secret ? "" : c.name ?? "") \(body) \(c.source ?? "") \(c.kind.rawValue)".lowercased()
            return words.allSatisfy { hay.contains($0) }
        }
        guard !words.isEmpty else { return found }
        func named(_ c: Clip) -> Bool {
            guard c.kind != .secret, let name = c.name?.lowercased() else { return false }
            return words.allSatisfy { name.contains($0) }
        }
        return found.filter(named) + found.filter { !named($0) }
    }

    // MARK: Tidy today

    public struct TidyRow: Identifiable, Equatable, Sendable {
        public var id: UUID { clip.id }
        public let clip: Clip
        public var keep: Bool
    }

    /// Today's copies, most pasted first, with a suggestion for each.
    public func tidyRows(since start: Date) -> [TidyRow] {
        clips.filter { !$0.pinned && $0.kind != .secret && $0.copiedAt >= start }
            .sorted { ($0.pasteCount, $0.copiedAt) > ($1.pasteCount, $1.copiedAt) }
            .map { TidyRow(clip: $0, keep: $0.pasteCount >= 3) }
    }

    /// When the reminder comes until you choose a time, in minutes after midnight: six in the evening.
    public static let usualTidyTime = 18 * 60
    /// Fewer copies than this are not worth a reminder.
    public static let worthTidying = 5

    /// Offered once a day from the time you chose, when there is enough to look through. `from` is in minutes after midnight.
    public func tidyIsDue(last: Date, from: Int = usualTidyTime, now: Date = Date(), calendar: Calendar = .current) -> Bool {
        let time = calendar.dateComponents([.hour, .minute], from: now)
        return (time.hour ?? 0) * 60 + (time.minute ?? 0) >= from && !calendar.isDate(last, inSameDayAs: now)
            && tidyRows(since: calendar.startOfDay(for: now)).count >= Self.worthTidying
    }
}

/// Copy several things in one trip, then paste them in order.
public struct Gathering: Sendable {
    public private(set) var items: [Clip] = []
    public private(set) var next = 0

    public init() {}

    /// A stack made from copies picked in the list, in the order they were picked.
    public init(items: [Clip]) { items.forEach { add($0) } }

    public var current: Clip? { next < items.count ? items[next] : nil }
    public var asList: String { items.map { $0.text.trimmed }.joined(separator: "\n") }
    /// One table row: tabs move to the next cell in any spreadsheet.
    public var asRow: String {
        items.map { $0.text.trimmed.replacingOccurrences(of: "\n", with: " ").replacingOccurrences(of: "\t", with: " ") }
            .joined(separator: "\t")
    }

    /// Secrets and pictures are left out.
    @discardableResult
    public mutating func add(_ clip: Clip) -> Bool {
        guard clip.kind != .secret, clip.kind != .image else { return false }
        items.append(clip)
        return true
    }
    public mutating func advance() -> Clip? {
        guard let c = current else { return nil }
        next += 1
        return c
    }
    public mutating func remove(_ id: UUID) {
        guard let i = items.firstIndex(where: { $0.id == id }) else { return }
        items.remove(at: i)
        if i < next { next -= 1 }
    }
}

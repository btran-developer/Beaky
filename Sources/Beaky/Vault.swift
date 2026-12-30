import CryptoKit
import Foundation
import Security
import BeakyCore

/// Keeps the history encrypted on disk, with its key in the Keychain.
/// If the key cannot be read, nothing is written: Beaky then remembers only until it quits.
final class Vault {
    let folder: URL
    private var key: SymmetricKey?

    init(folder: URL, key: SymmetricKey?) {
        self.folder = folder
        self.key = key
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                 attributes: [.posixPermissions: 0o700])
    }

    /// Starts locked. macOS may put up a question before it hands over the key, so `unlock` comes later.
    static func standard() -> Vault {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return Vault(folder: base.appendingPathComponent("Beaky", isDirectory: true), key: nil)
    }

    func unlock(with key: SymmetricKey) { self.key = key }

    private var historyFile: URL { folder.appendingPathComponent("history.beaky") }

    /// The last `load` found a history that it could not read, and moved it aside.
    private(set) var setAside = false

    func load() -> [Clip] {
        guard FileManager.default.fileExists(atPath: historyFile.path), key != nil else { return [] }
        if let data = open(historyFile), let clips = try? JSONDecoder().decode([Clip].self, from: data) { return clips }
        // Never write over something that might still be recoverable.
        let aside = folder.appendingPathComponent("unreadable-\(Int(Date().timeIntervalSince1970)).beaky")
        try? FileManager.default.moveItem(at: historyFile, to: aside)
        setAside = true
        return []
    }

    /// False when nothing was written. The file from before is then still there, and so are its pictures.
    @discardableResult
    func save(_ history: History) -> Bool {
        // While locked, the pictures on disk belong to a history that has not been read yet.
        guard key != nil, let data = try? JSONEncoder().encode(history.saved), seal(data, to: historyFile) else { return false }
        let wanted = Set(history.saved.compactMap(\.imageFile))
        for name in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        where name.hasSuffix(".picture") && !wanted.contains(name) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(name))
        }
        return true
    }

    // Habits hold app names and counts, never what was copied. They are encrypted all the same.
    private var habitsFile: URL { folder.appendingPathComponent("habits.beaky") }
    func loadHabits() -> Habits { open(habitsFile).flatMap { try? JSONDecoder().decode(Habits.self, from: $0) } ?? Habits() }
    func save(_ habits: Habits) { if let data = try? JSONEncoder().encode(habits) { seal(data, to: habitsFile) } }

    /// The name comes from the picture itself, so copying it twice keeps one file.
    func savePicture(_ png: Data) -> String? {
        guard let key else { return nil }
        let mark = HMAC<SHA256>.authenticationCode(for: png, using: key).prefix(16)
        let name = mark.map { String(format: "%02x", $0) }.joined() + ".picture"
        return seal(png, to: folder.appendingPathComponent(name)) ? name : nil
    }

    func picture(_ name: String) -> Data? { open(folder.appendingPathComponent(name)) }

    @discardableResult
    private func seal(_ data: Data, to url: URL) -> Bool {
        guard let key, let box = try? AES.GCM.seal(data, using: key).combined else { return false }
        return (try? box.write(to: url, options: .atomic)) != nil
    }

    private func open(_ url: URL) -> Data? {
        guard let key, let data = try? Data(contentsOf: url), let box = try? AES.GCM.SealedBox(combined: data) else { return nil }
        return try? AES.GCM.open(box, using: key)
    }
}

enum Keychain {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "app.beaky.history",
        kSecAttrAccount as String: "history key",
    ]

    /// Asks only whether a key is there, not for the key itself, so macOS puts up no question.
    static var isNew: Bool {
        var ask = query
        ask[kSecReturnAttributes as String] = true
        return SecItemCopyMatching(ask as CFDictionary, nil) == errSecItemNotFound
    }

    /// Reads the key, or makes one if there has never been one. Nil if the Keychain says no.
    static func key() -> SymmetricKey? {
        var ask = query, found: CFTypeRef?
        ask[kSecReturnData as String] = true
        switch SecItemCopyMatching(ask as CFDictionary, &found) {
        case errSecSuccess:
            return (found as? Data).map { SymmetricKey(data: $0) }
        case errSecItemNotFound:
            let key = SymmetricKey(size: .bits256)
            var add = query
            add[kSecValueData as String] = key.withUnsafeBytes { Data($0) }
            add[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            return SecItemAdd(add as CFDictionary, nil) == errSecSuccess ? key : nil
        default:
            return nil
        }
    }
}

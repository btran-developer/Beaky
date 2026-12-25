import AppKit
import UniformTypeIdentifiers

/// Takes pictures dragged onto Beaky's window or its menu bar icon.
@MainActor
final class PictureDrop: NSObject, NSWindowDelegate {
    var onPicture: ((Data) -> Void)?
    var onNothing: (() -> Void)?
    static let types: [NSPasteboard.PasteboardType] = [.fileURL] + data + NSFilePromiseReceiver.readableDraggedTypes.map { .init($0) }
    private static let data: [NSPasteboard.PasteboardType] = [.png, .tiff, .init("public.jpeg"), .init("public.heic")]
    private static let most = 10
    private let queue = OperationQueue()

    func attach(to window: NSWindow) { window.registerForDraggedTypes(Self.types) }

    @objc func draggingEntered(_ info: NSDraggingInfo) -> NSDragOperation { takes(info.draggingPasteboard) ? .copy : [] }
    @objc func draggingUpdated(_ info: NSDraggingInfo) -> NSDragOperation { takes(info.draggingPasteboard) ? .copy : [] }
    @objc func prepareForDragOperation(_ info: NSDraggingInfo) -> Bool { true }
    @objc func performDragOperation(_ info: NSDraggingInfo) -> Bool { take(info.draggingPasteboard) }

    private func files(_ board: NSPasteboard) -> [URL] {
        board.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true, .urlReadingContentsConformToTypes: [UTType.image.identifier]]) as? [URL] ?? []
    }

    /// Whether what is being dragged might be a picture. Looks only at its kind, not at what it holds.
    static func mayHold(_ board: NSPasteboard) -> Bool { board.availableType(from: types) != nil }

    private func takes(_ board: NSPasteboard) -> Bool {
        !files(board).isEmpty || board.availableType(from: Self.data) != nil || board.canReadObject(forClasses: [NSFilePromiseReceiver.self], options: nil)
    }

    private func take(_ board: NSPasteboard) -> Bool {
        let urls = files(board)
        if !urls.isEmpty {
            for u in urls.prefix(Self.most) { read(u, thenDelete: false) }
            return true
        }
        if let data = Self.data.lazy.compactMap({ board.data(forType: $0) }).first { convert(data); return true }
        // Some apps, such as Photos, only write the file once it is dropped.
        let promises = board.readObjects(forClasses: [NSFilePromiseReceiver.self]) as? [NSFilePromiseReceiver] ?? []
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("drop-\(UUID())", isDirectory: true)
        guard !promises.isEmpty, (try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)) != nil else { return false }
        for p in promises.prefix(Self.most) {
            p.receivePromisedFiles(atDestination: folder, options: [:], operationQueue: queue) { [weak self] url, error in
                let failed = error != nil
                Task { @MainActor in failed ? self?.onNothing?() : self?.read(url, thenDelete: true) }
            }
        }
        return true
    }

    private func read(_ url: URL, thenDelete: Bool) {
        // Read now, while macOS still lets the sandbox open the dropped file.
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0
        let data = size < 100_000_000 ? try? Data(contentsOf: url) : nil
        if thenDelete { try? FileManager.default.removeItem(at: url) }
        guard let data else { onNothing?(); return }
        convert(data)
    }

    private func convert(_ data: Data) {
        Task { [weak self] in
            let png = await Task.detached(priority: .userInitiated) { () -> Data? in
                if data.starts(with: [0x89, 0x50, 0x4E, 0x47]) { return data }
                return NSBitmapImageRep(data: data)?.representation(using: .png, properties: [:])
            }.value
            guard let png, png.count < 25_000_000 else { self?.onNothing?(); return }
            self?.onPicture?(png)
        }
    }
}

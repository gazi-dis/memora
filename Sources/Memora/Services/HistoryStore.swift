import Foundation
import AppKit
import CryptoKit

final class HistoryStore: ObservableObject {
    static let shared = HistoryStore()

    @Published private(set) var items: [HistoryItem] = []

    private let appSupportURL: URL
    private let imagesURL: URL
    private let historyFileURL: URL
    private let imageCache = NSCache<NSString, NSImage>()
    private let ioQueue = DispatchQueue(label: "com.gazi.memora.historyStore", qos: .utility)

    private init() {
        let fm = FileManager.default
        let base = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? fm.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        self.appSupportURL = base.appendingPathComponent("Memora", isDirectory: true)
        self.imagesURL = appSupportURL.appendingPathComponent("images", isDirectory: true)
        self.historyFileURL = appSupportURL.appendingPathComponent("history.json")

        try? fm.createDirectory(at: appSupportURL, withIntermediateDirectories: true)
        try? fm.createDirectory(at: imagesURL, withIntermediateDirectories: true)

        load()
    }

    func imageURL(for fileName: String) -> URL {
        imagesURL.appendingPathComponent(fileName)
    }

    func loadImage(for item: HistoryItem) -> NSImage? {
        guard let fileName = item.imageFileName else { return nil }
        if let cached = imageCache.object(forKey: fileName as NSString) {
            return cached
        }
        let url = imageURL(for: fileName)
        guard let image = NSImage(contentsOf: url) else { return nil }
        imageCache.setObject(image, forKey: fileName as NSString)
        return image
    }

    func addText(_ text: String, sourceApp: String?) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let hash = sha256(Data(text.utf8))

        DispatchQueue.main.async {
            if let existingIndex = self.items.firstIndex(where: { $0.contentHash == hash && $0.kind == .text }) {
                var existing = self.items.remove(at: existingIndex)
                existing.updatedAt = Date()
                self.items.insert(existing, at: 0)
                self.sortAndTrim()
                self.save()
                return
            }

            let item = HistoryItem(
                kind: .text,
                textContent: text,
                sourceApp: sourceApp,
                contentHash: hash
            )
            self.items.insert(item, at: 0)
            self.sortAndTrim()
            self.save()
        }
    }

    func addImage(_ image: NSImage, kind: HistoryItemKind = .image, sourceApp: String?) {
        guard let pngData = pngData(from: image) else { return }
        let hash = sha256(pngData)
        let pixelSize = imagePixelSize(image)

        DispatchQueue.main.async {
            if let existingIndex = self.items.firstIndex(where: { $0.contentHash == hash && $0.isVisual }) {
                var existing = self.items.remove(at: existingIndex)
                existing.updatedAt = Date()
                if kind == .screenshot {
                    existing.kind = .screenshot
                }
                self.items.insert(existing, at: 0)
                self.sortAndTrim()
                self.save()
                return
            }

            let id = UUID()
            let fileName = "\(id.uuidString).png"
            let destURL = self.imageURL(for: fileName)

            self.ioQueue.async {
                try? pngData.write(to: destURL, options: .atomic)
            }
            self.imageCache.setObject(image, forKey: fileName as NSString)

            let item = HistoryItem(
                id: id,
                kind: kind,
                imageFileName: fileName,
                imageWidth: pixelSize.width,
                imageHeight: pixelSize.height,
                sourceApp: sourceApp,
                contentHash: hash
            )
            self.items.insert(item, at: 0)
            self.sortAndTrim()
            self.save()
        }
    }

    func updateTextItem(_ item: HistoryItem, newText: String) {
        let hash = sha256(Data(newText.utf8))
        DispatchQueue.main.async {
            guard let idx = self.items.firstIndex(where: { $0.id == item.id }) else { return }
            self.items[idx].textContent = newText
            self.items[idx].updatedAt = Date()
            self.items[idx].contentHash = hash
            self.save()
        }
    }

    func updateImageItem(_ item: HistoryItem, newImage: NSImage) {
        guard let pngData = pngData(from: newImage) else { return }
        let hash = sha256(pngData)
        let pixelSize = imagePixelSize(newImage)

        DispatchQueue.main.async {
            guard let idx = self.items.firstIndex(where: { $0.id == item.id }) else { return }
            let fileName = self.items[idx].imageFileName ?? "\(item.id.uuidString).png"
            let destURL = self.imageURL(for: fileName)

            self.ioQueue.async {
                try? pngData.write(to: destURL, options: .atomic)
            }
            self.imageCache.setObject(newImage, forKey: fileName as NSString)

            self.items[idx].imageFileName = fileName
            self.items[idx].imageWidth = pixelSize.width
            self.items[idx].imageHeight = pixelSize.height
            self.items[idx].updatedAt = Date()
            self.items[idx].contentHash = hash
            self.save()
        }
    }

    func togglePin(_ item: HistoryItem) {
        DispatchQueue.main.async {
            guard let idx = self.items.firstIndex(where: { $0.id == item.id }) else { return }
            self.items[idx].isPinned.toggle()
            self.sortAndTrim()
            self.save()
        }
    }

    func delete(_ item: HistoryItem) {
        DispatchQueue.main.async {
            if let fileName = item.imageFileName {
                self.imageCache.removeObject(forKey: fileName as NSString)
                let url = self.imageURL(for: fileName)
                self.ioQueue.async {
                    try? FileManager.default.removeItem(at: url)
                }
            }
            self.items.removeAll { $0.id == item.id }
            self.save()
        }
    }

    func clearUnpinned() {
        DispatchQueue.main.async {
            let removed = self.items.filter { !$0.isPinned }
            for item in removed {
                if let fileName = item.imageFileName {
                    self.imageCache.removeObject(forKey: fileName as NSString)
                    let url = self.imageURL(for: fileName)
                    self.ioQueue.async {
                        try? FileManager.default.removeItem(at: url)
                    }
                }
            }
            self.items.removeAll { !$0.isPinned }
            self.save()
        }
    }

    func copyToPasteboard(_ item: HistoryItem) {
        ClipboardMonitor.shared.markInternalWrite()
        let pb = NSPasteboard.general
        pb.clearContents()

        switch item.kind {
        case .text:
            if let text = item.textContent {
                pb.setString(text, forType: .string)
            }
        case .image, .screenshot:
            if let image = loadImage(for: item) {
                pb.writeObjects([image])
            }
        }
    }

    func copyImageToPasteboard(_ image: NSImage) {
        ClipboardMonitor.shared.markInternalWrite()
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([image])
    }

    func copyTextToPasteboard(_ text: String) {
        ClipboardMonitor.shared.markInternalWrite()
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: historyFileURL) else { return }
        if let decoded = try? JSONDecoder().decode([HistoryItem].self, from: data) {
            self.items = decoded
            sortAndTrim()
        }
    }

    private func save() {
        let snapshot = items
        ioQueue.async {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted]
            if let data = try? encoder.encode(snapshot) {
                try? data.write(to: self.historyFileURL, options: .atomic)
            }
        }
    }

    private func sortAndTrim() {
        // Keep pinned items first, then most recently updated
        items.sort { lhs, rhs in
            if lhs.isPinned != rhs.isPinned {
                return lhs.isPinned && !rhs.isPinned
            }
            return lhs.updatedAt > rhs.updatedAt
        }

        let maxItems = max(20, AppSettings.shared.maxHistoryItems)
        let unpinnedCount = items.filter { !$0.isPinned }.count
        if unpinnedCount > maxItems {
            var toRemove = unpinnedCount - maxItems
            var kept: [HistoryItem] = []
            for item in items.reversed() {
                if !item.isPinned && toRemove > 0 {
                    toRemove -= 1
                    if let fileName = item.imageFileName {
                        imageCache.removeObject(forKey: fileName as NSString)
                        let url = imageURL(for: fileName)
                        ioQueue.async {
                            try? FileManager.default.removeItem(at: url)
                        }
                    }
                } else {
                    kept.append(item)
                }
            }
            items = kept.reversed()
        }
    }

    // MARK: - Helpers

    private func pngData(from image: NSImage) -> Data? {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else {
            return nil
        }
        return bitmap.representation(using: .png, properties: [:])
    }

    private func imagePixelSize(_ image: NSImage) -> (width: Int, height: Int) {
        if let rep = image.representations.first, rep.pixelsWide > 0, rep.pixelsHigh > 0 {
            return (rep.pixelsWide, rep.pixelsHigh)
        }
        return (Int(image.size.width), Int(image.size.height))
    }

    private func sha256(_ data: Data) -> String {
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}

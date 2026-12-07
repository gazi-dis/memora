import Foundation

enum HistoryItemKind: String, Codable, CaseIterable {
    case text
    case image
    case screenshot
}

struct HistoryItem: Identifiable, Codable, Equatable {
    let id: UUID
    var kind: HistoryItemKind
    let createdAt: Date
    var updatedAt: Date
    var textContent: String?
    var imageFileName: String?
    var imageWidth: Int?
    var imageHeight: Int?
    var sourceApp: String?
    var isPinned: Bool
    var contentHash: String

    init(
        id: UUID = UUID(),
        kind: HistoryItemKind,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        textContent: String? = nil,
        imageFileName: String? = nil,
        imageWidth: Int? = nil,
        imageHeight: Int? = nil,
        sourceApp: String? = nil,
        isPinned: Bool = false,
        contentHash: String
    ) {
        self.id = id
        self.kind = kind
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.textContent = textContent
        self.imageFileName = imageFileName
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.sourceApp = sourceApp
        self.isPinned = isPinned
        self.contentHash = contentHash
    }

    var isVisual: Bool {
        kind == .image || kind == .screenshot
    }

    var previewTitle: String {
        if let text = textContent {
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            let singleLine = trimmed.replacingOccurrences(of: "\n", with: " ")
            if singleLine.count > 80 {
                return String(singleLine.prefix(80)) + "…"
            }
            return singleLine.isEmpty ? "(Empty)" : singleLine
        }
        if let w = imageWidth, let h = imageHeight {
            return "\(w) × \(h) px"
        }
        return "Image"
    }
}

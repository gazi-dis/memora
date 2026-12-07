import Foundation
import AppKit

final class ClipboardMonitor {
    static let shared = ClipboardMonitor()

    private var timer: Timer?
    private var lastChangeCount: Int = NSPasteboard.general.changeCount
    private var ignoreNextChange = false

    private init() {}

    func start() {
        stop()
        lastChangeCount = NSPasteboard.general.changeCount
        timer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { [weak self] _ in
            self?.checkPasteboard()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func markInternalWrite() {
        ignoreNextChange = true
    }

    private func checkPasteboard() {
        let pb = NSPasteboard.general
        let currentCount = pb.changeCount
        guard currentCount != lastChangeCount else { return }
        lastChangeCount = currentCount

        if ignoreNextChange {
            ignoreNextChange = false
            return
        }

        let frontApp = NSWorkspace.shared.frontmostApplication?.localizedName

        // Check for image first (screenshots copied with Cmd+Ctrl+Shift+4 or Copy Image)
        if let image = NSImage(pasteboard: pb) {
            HistoryStore.shared.addImage(image, kind: .image, sourceApp: frontApp)
            CopyFeedbackManager.shared.notifyCopied(kind: .image, image: image)
            return
        }

        // Check for plain text
        if let text = pb.string(forType: .string), !text.isEmpty {
            HistoryStore.shared.addText(text, sourceApp: frontApp)
            CopyFeedbackManager.shared.notifyCopied(kind: .text, textPreview: text)
        }
    }
}

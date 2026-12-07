import Foundation
import AppKit

final class ScreenshotWatcher {
    static let shared = ScreenshotWatcher()

    private var timer: Timer?
    private var seenFiles: Set<String> = []
    private var startDate = Date()

    private init() {}

    func start() {
        stop()
        startDate = Date()
        seedExistingFiles()

        timer = Timer.scheduledTimer(withTimeInterval: 1.2, repeats: true) { [weak self] _ in
            self?.scanFolders()
        }
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func captureAreaScreenshot() {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("memora_shot_\(UUID().uuidString).png")
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        task.arguments = ["-i", tempURL.path]
        task.terminationHandler = { _ in
            DispatchQueue.main.async {
                if FileManager.default.fileExists(atPath: tempURL.path),
                   let image = NSImage(contentsOf: tempURL) {
                    HistoryStore.shared.addImage(image, kind: .screenshot, sourceApp: "Memora Capture")
                    HistoryStore.shared.copyImageToPasteboard(image)
                    CopyFeedbackManager.shared.notifyCopied(kind: .screenshot, image: image)
                }
                try? FileManager.default.removeItem(at: tempURL)
            }
        }
        try? task.run()
    }

    func captureFullscreenScreenshot() {
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("memora_full_\(UUID().uuidString).png")
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        task.arguments = ["-x", tempURL.path]
        task.terminationHandler = { _ in
            DispatchQueue.main.async {
                if FileManager.default.fileExists(atPath: tempURL.path),
                   let image = NSImage(contentsOf: tempURL) {
                    HistoryStore.shared.addImage(image, kind: .screenshot, sourceApp: "Memora Capture")
                    HistoryStore.shared.copyImageToPasteboard(image)
                    CopyFeedbackManager.shared.notifyCopied(kind: .screenshot, image: image)
                }
                try? FileManager.default.removeItem(at: tempURL)
            }
        }
        try? task.run()
    }

    private func watchedDirectories() -> [URL] {
        var dirs: [URL] = []
        let fm = FileManager.default

        // Check user's configured screencapture location
        if let customPath = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location") {
            let expanded = (customPath as NSString).expandingTildeInPath
            dirs.append(URL(fileURLWithPath: expanded, isDirectory: true))
        }

        if let desktop = fm.urls(for: .desktopDirectory, in: .userDomainMask).first {
            dirs.append(desktop)
        }
        if let pictures = fm.urls(for: .picturesDirectory, in: .userDomainMask).first {
            dirs.append(pictures.appendingPathComponent("Screenshots", isDirectory: true))
        }

        var unique: [URL] = []
        for d in dirs where !unique.contains(where: { $0.path == d.path }) {
            unique.append(d)
        }
        return unique
    }

    private func seedExistingFiles() {
        let fm = FileManager.default
        for dir in watchedDirectories() {
            guard let contents = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil) else { continue }
            for url in contents where isScreenshotFile(url) {
                seenFiles.insert(url.path)
            }
        }
    }

    private func scanFolders() {
        guard AppSettings.shared.watchScreenshots else { return }
        let fm = FileManager.default

        for dir in watchedDirectories() {
            guard let contents = try? fm.contentsOfDirectory(
                at: dir,
                includingPropertiesForKeys: [.creationDateKey],
                options: [.skipsHiddenFiles]
            ) else { continue }

            for url in contents where isScreenshotFile(url) {
                if seenFiles.contains(url.path) { continue }
                seenFiles.insert(url.path)

                if let attrs = try? url.resourceValues(forKeys: [.creationDateKey]),
                   let created = attrs.creationDate,
                   created >= startDate.addingTimeInterval(-2) {
                    // Wait slightly in case macOS is still flushing PNG bytes
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        if let image = NSImage(contentsOf: url) {
                            HistoryStore.shared.addImage(image, kind: .screenshot, sourceApp: "macOS Screenshot")
                            CopyFeedbackManager.shared.notifyCopied(kind: .screenshot, image: image)
                        }
                    }
                }
            }
        }
    }

    private func isScreenshotFile(_ url: URL) -> Bool {
        let ext = url.pathExtension.lowercased()
        guard ["png", "jpg", "jpeg", "tiff"].contains(ext) else { return false }
        let name = url.lastPathComponent
        // macOS default screenshot prefixes (English, Turkish, German, French, etc.)
        return name.hasPrefix("Screenshot ")
            || name.hasPrefix("Screen Shot ")
            || name.hasPrefix("Ekran Resmi ")
            || name.hasPrefix("Bildschirmfoto ")
            || name.hasPrefix("Capture d’écran ")
            || name.hasPrefix("Capture d'écran ")
            || name.hasPrefix("Captura de pantalla ")
            || name.hasPrefix("CleanShot ")
    }
}

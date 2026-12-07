import AppKit
import SwiftUI

final class EditorWindowController {
    static let shared = EditorWindowController()

    private var window: NSWindow?

    private init() {}

    func open(item: HistoryItem) {
        let contentView: AnyView
        if item.isVisual {
            contentView = AnyView(ImageEditorView(item: item))
        } else {
            contentView = AnyView(TextEditorView(item: item))
        }

        let hosting = NSHostingController(rootView: contentView)
        hosting.sizingOptions = []

        let defaultSize = NSSize(width: 1120, height: 780)

        if let existing = window {
            existing.contentViewController = hosting
            existing.title = LocalizationManager.shared.t("editor.title")
            if existing.frame.width < 900 || existing.frame.height < 640 {
                existing.setContentSize(defaultSize)
                existing.center()
            }
            NSApp.activate(ignoringOtherApps: true)
            existing.makeKeyAndOrderFront(nil)
            return
        }

        let win = NSWindow(
            contentRect: NSRect(origin: .zero, size: defaultSize),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        win.title = LocalizationManager.shared.t("editor.title")
        win.contentViewController = hosting
        win.minSize = NSSize(width: 820, height: 580)
        win.setContentSize(defaultSize)
        win.center()
        win.isReleasedWhenClosed = false

        self.window = win
        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }
}

import SwiftUI
import AppKit
import Combine

@main
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    static weak var shared: AppDelegate?

    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }

    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?
    private var cancellables = Set<AnyCancellable>()

    func applicationDidFinishLaunching(_ notification: Notification) {
        AppDelegate.shared = self
        NSApp.setActivationPolicy(.accessory)

        setupStatusBar()
        ClipboardMonitor.shared.start()
        ScreenshotWatcher.shared.start()
        setupHotKeys()

        LocalizationManager.shared.$currentLanguage
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.rebuildMenu()
                self?.settingsWindow?.title = LocalizationManager.shared.t("settings.title")
            }
            .store(in: &cancellables)
    }

    private func setupStatusBar() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "clipboard.fill", accessibilityDescription: "Memora")
            button.image?.isTemplate = true
        }
        self.statusItem = item
        rebuildMenu()
    }

    private func rebuildMenu() {
        let l10n = LocalizationManager.shared
        let menu = NSMenu()

        let openWidget = NSMenuItem(
            title: "\(l10n.t("menu.openWidget")) (\(AppSettings.shared.toggleWidgetShortcut.displayString))",
            action: #selector(toggleFloatingWidget),
            keyEquivalent: ""
        )
        openWidget.target = self
        menu.addItem(openWidget)

        let captureArea = NSMenuItem(
            title: "\(l10n.t("menu.captureArea")) (\(AppSettings.shared.captureScreenshotShortcut.displayString))",
            action: #selector(captureAreaAction),
            keyEquivalent: ""
        )
        captureArea.target = self
        menu.addItem(captureArea)

        let captureFull = NSMenuItem(
            title: l10n.t("menu.captureFull"),
            action: #selector(captureFullAction),
            keyEquivalent: ""
        )
        captureFull.target = self
        menu.addItem(captureFull)

        let openEditor = NSMenuItem(
            title: "\(l10n.t("menu.openEditor")) (\(AppSettings.shared.openEditorShortcut.displayString))",
            action: #selector(openLatestInEditor),
            keyEquivalent: ""
        )
        openEditor.target = self
        menu.addItem(openEditor)

        menu.addItem(NSMenuItem.separator())

        let settingsItem = NSMenuItem(
            title: l10n.t("menu.settings"),
            action: #selector(openSettingsAction),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        let aboutItem = NSMenuItem(
            title: l10n.t("menu.about"),
            action: #selector(openAboutAction),
            keyEquivalent: ""
        )
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(NSMenuItem.separator())

        let quitItem = NSMenuItem(
            title: l10n.t("menu.quit"),
            action: #selector(quitApp),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem?.menu = menu
    }

    private func setupHotKeys() {
        let hotkeys = GlobalHotKeyManager.shared
        hotkeys.onToggleWidget = {
            FloatingWidgetPanel.shared.toggle()
        }
        hotkeys.onCaptureScreenshot = {
            ScreenshotWatcher.shared.captureAreaScreenshot()
        }
        hotkeys.onOpenEditor = { [weak self] in
            self?.openLatestInEditor()
        }
        hotkeys.reregisterAll()
    }

    @objc func toggleFloatingWidget() {
        FloatingWidgetPanel.shared.toggle()
    }

    @objc private func captureAreaAction() {
        ScreenshotWatcher.shared.captureAreaScreenshot()
    }

    @objc private func captureFullAction() {
        ScreenshotWatcher.shared.captureFullscreenScreenshot()
    }

    @objc func openLatestInEditor() {
        if let latest = HistoryStore.shared.items.first {
            EditorWindowController.shared.open(item: latest)
        } else {
            FloatingWidgetPanel.shared.showPanel()
        }
    }

    @objc private func openSettingsAction() {
        openSettings(tab: .general)
    }

    @objc private func openAboutAction() {
        openSettings(tab: .about)
    }

    func openSettings(tab: SettingsTab = .general) {
        let hosting = NSHostingController(rootView: SettingsView(selectedTab: tab))
        hosting.sizingOptions = []
        if let win = settingsWindow {
            win.contentViewController = hosting
            win.title = LocalizationManager.shared.t("settings.title")
            win.setContentSize(NSSize(width: 500, height: 370))
            win.center()
            NSApp.activate(ignoringOtherApps: true)
            win.makeKeyAndOrderFront(nil)
            win.orderFrontRegardless()
            return
        }

        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 500, height: 370),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        win.title = LocalizationManager.shared.t("settings.title")
        win.contentViewController = hosting
        win.setContentSize(NSSize(width: 500, height: 370))
        win.center()
        win.isReleasedWhenClosed = false
        win.delegate = self
        self.settingsWindow = win

        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        if sender == settingsWindow {
            sender.orderOut(nil)
            return false
        }
        return true
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

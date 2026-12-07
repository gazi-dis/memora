import Foundation
import Combine

final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private let defaults = UserDefaults.standard

    private enum Keys {
        static let language = "memora.language"
        static let maxHistoryItems = "memora.maxHistoryItems"
        static let watchScreenshots = "memora.watchScreenshots"
        static let notifyOnTextCopy = "memora.notify.onTextCopy"
        static let notifyOnImageCopy = "memora.notify.onImageCopy"
        static let showCopyPopup = "memora.notify.showPopup"
        static let playCopySound = "memora.notify.playSound"
        static let toggleWidgetShortcut = "memora.shortcut.toggleWidget"
        static let captureScreenshotShortcut = "memora.shortcut.captureScreenshot"
        static let openEditorShortcut = "memora.shortcut.openEditor"
    }

    @Published var languageCode: String {
        didSet {
            defaults.set(languageCode, forKey: Keys.language)
            LocalizationManager.shared.currentLanguage = AppLanguage(rawValue: languageCode) ?? .english
        }
    }

    @Published var maxHistoryItems: Int {
        didSet {
            defaults.set(maxHistoryItems, forKey: Keys.maxHistoryItems)
        }
    }

    @Published var watchScreenshots: Bool {
        didSet {
            defaults.set(watchScreenshots, forKey: Keys.watchScreenshots)
        }
    }

    @Published var notifyOnTextCopy: Bool {
        didSet {
            defaults.set(notifyOnTextCopy, forKey: Keys.notifyOnTextCopy)
        }
    }

    @Published var notifyOnImageCopy: Bool {
        didSet {
            defaults.set(notifyOnImageCopy, forKey: Keys.notifyOnImageCopy)
        }
    }

    @Published var showCopyPopup: Bool {
        didSet {
            defaults.set(showCopyPopup, forKey: Keys.showCopyPopup)
        }
    }

    @Published var playCopySound: Bool {
        didSet {
            defaults.set(playCopySound, forKey: Keys.playCopySound)
        }
    }

    @Published var toggleWidgetShortcut: ShortcutConfig {
        didSet {
            saveShortcut(toggleWidgetShortcut, key: Keys.toggleWidgetShortcut)
            GlobalHotKeyManager.shared.reregisterAll()
        }
    }

    @Published var captureScreenshotShortcut: ShortcutConfig {
        didSet {
            saveShortcut(captureScreenshotShortcut, key: Keys.captureScreenshotShortcut)
            GlobalHotKeyManager.shared.reregisterAll()
        }
    }

    @Published var openEditorShortcut: ShortcutConfig {
        didSet {
            saveShortcut(openEditorShortcut, key: Keys.openEditorShortcut)
            GlobalHotKeyManager.shared.reregisterAll()
        }
    }

    @Published var launchAtLogin: Bool {
        didSet {
            LaunchAtLoginManager.shared.setEnabled(launchAtLogin)
        }
    }

    private init() {
        let savedLang = defaults.string(forKey: Keys.language) ?? AppLanguage.english.rawValue
        self.languageCode = savedLang
        LocalizationManager.shared.currentLanguage = AppLanguage(rawValue: savedLang) ?? .english

        let savedMax = defaults.integer(forKey: Keys.maxHistoryItems)
        self.maxHistoryItems = savedMax > 0 ? savedMax : 200

        if defaults.object(forKey: Keys.watchScreenshots) == nil {
            self.watchScreenshots = true
        } else {
            self.watchScreenshots = defaults.bool(forKey: Keys.watchScreenshots)
        }

        self.notifyOnTextCopy = defaults.object(forKey: Keys.notifyOnTextCopy) == nil ? true : defaults.bool(forKey: Keys.notifyOnTextCopy)
        self.notifyOnImageCopy = defaults.object(forKey: Keys.notifyOnImageCopy) == nil ? true : defaults.bool(forKey: Keys.notifyOnImageCopy)
        self.showCopyPopup = defaults.object(forKey: Keys.showCopyPopup) == nil ? true : defaults.bool(forKey: Keys.showCopyPopup)
        self.playCopySound = defaults.object(forKey: Keys.playCopySound) == nil ? true : defaults.bool(forKey: Keys.playCopySound)

        self.toggleWidgetShortcut = Self.loadShortcut(defaults: defaults, key: Keys.toggleWidgetShortcut) ?? .defaultToggleWidget
        self.captureScreenshotShortcut = Self.loadShortcut(defaults: defaults, key: Keys.captureScreenshotShortcut) ?? .defaultCaptureScreenshot
        self.openEditorShortcut = Self.loadShortcut(defaults: defaults, key: Keys.openEditorShortcut) ?? .defaultOpenEditor

        self.launchAtLogin = LaunchAtLoginManager.shared.isEnabled
    }

    func resetShortcutsToDefault() {
        toggleWidgetShortcut = .defaultToggleWidget
        captureScreenshotShortcut = .defaultCaptureScreenshot
        openEditorShortcut = .defaultOpenEditor
    }

    private func saveShortcut(_ config: ShortcutConfig, key: String) {
        if let data = try? JSONEncoder().encode(config) {
            defaults.set(data, forKey: key)
        }
    }

    private static func loadShortcut(defaults: UserDefaults, key: String) -> ShortcutConfig? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(ShortcutConfig.self, from: data)
    }
}

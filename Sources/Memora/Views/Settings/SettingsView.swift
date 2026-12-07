import SwiftUI

enum SettingsTab: String, CaseIterable {
    case general
    case notifications
    case shortcuts
    case about
}

struct SettingsView: View {
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var l10n = LocalizationManager.shared
    @State var selectedTab: SettingsTab = .general

    var body: some View {
        TabView(selection: $selectedTab) {
            generalTab
                .tabItem {
                    Label(l10n.t("settings.tab.general"), systemImage: "gearshape")
                }
                .tag(SettingsTab.general)

            notificationsTab
                .tabItem {
                    Label(l10n.t("settings.tab.notifications"), systemImage: "bell.badge")
                }
                .tag(SettingsTab.notifications)

            shortcutsTab
                .tabItem {
                    Label(l10n.t("settings.tab.shortcuts"), systemImage: "command")
                }
                .tag(SettingsTab.shortcuts)

            AboutView()
                .tabItem {
                    Label(l10n.t("settings.tab.about"), systemImage: "info.circle")
                }
                .tag(SettingsTab.about)
        }
        .frame(width: 480, height: 340)
        .padding(8)
    }

    private var generalTab: some View {
        Form {
            Picker(l10n.t("settings.general.language"), selection: $settings.languageCode) {
                ForEach(AppLanguage.allCases) { lang in
                    Text(lang.displayName).tag(lang.rawValue)
                }
            }

            Toggle(l10n.t("settings.general.launchAtLogin"), isOn: $settings.launchAtLogin)

            Toggle(l10n.t("settings.general.watchScreenshots"), isOn: $settings.watchScreenshots)

            Stepper(
                "\(l10n.t("settings.general.maxHistory")): \(settings.maxHistoryItems)",
                value: $settings.maxHistoryItems,
                in: 50...1000,
                step: 50
            )
        }
        .formStyle(.grouped)
        .padding(8)
    }

    private var notificationsTab: some View {
        Form {
            Toggle(l10n.t("settings.notifications.notifyText"), isOn: $settings.notifyOnTextCopy)
            Toggle(l10n.t("settings.notifications.notifyImage"), isOn: $settings.notifyOnImageCopy)
            Toggle(l10n.t("settings.notifications.showPopup"), isOn: $settings.showCopyPopup)
            Toggle(l10n.t("settings.notifications.playSound"), isOn: $settings.playCopySound)
        }
        .formStyle(.grouped)
        .padding(8)
    }

    private var shortcutsTab: some View {
        VStack(spacing: 14) {
            Form {
                HStack {
                    Text(l10n.t("settings.shortcuts.toggleWidget"))
                    Spacer()
                    ShortcutRecorderView(shortcut: $settings.toggleWidgetShortcut)
                }

                HStack {
                    Text(l10n.t("settings.shortcuts.captureScreenshot"))
                    Spacer()
                    ShortcutRecorderView(shortcut: $settings.captureScreenshotShortcut)
                }

                HStack {
                    Text(l10n.t("settings.shortcuts.openEditor"))
                    Spacer()
                    ShortcutRecorderView(shortcut: $settings.openEditorShortcut)
                }
            }
            .formStyle(.grouped)

            Text(l10n.t("settings.shortcuts.hint"))
                .font(.system(size: 11.5))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)

            HStack {
                Spacer()
                Button(l10n.t("settings.shortcuts.reset")) {
                    settings.resetShortcutsToDefault()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
        }
    }
}

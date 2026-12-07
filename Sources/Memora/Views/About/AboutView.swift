import SwiftUI
import AppKit

struct AboutView: View {
    @ObservedObject private var l10n = LocalizationManager.shared

    private var currentArch: String {
        #if arch(arm64)
        return "Apple Silicon (arm64)"
        #elseif arch(x86_64)
        return "Intel (x86_64)"
        #else
        return "Universal"
        #endif
    }

    var body: some View {
        VStack(spacing: 14) {
            if let icon = NSApp.applicationIconImage {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 72, height: 72)
                    .cornerRadius(16)
                    .shadow(color: .black.opacity(0.18), radius: 6, y: 2)
            } else {
                Image(systemName: "clipboard.fill")
                    .font(.system(size: 46))
                    .foregroundColor(.accentColor)
            }

            Text("Memora")
                .font(.system(size: 22, weight: .bold))

            Text(l10n.t("about.tagline"))
                .font(.system(size: 12.5))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            VStack(spacing: 8) {
                infoRow(label: l10n.t("about.version"), value: "1.0.0")
                infoRow(label: l10n.t("about.architecture"), value: "Universal (M1/arm64 & Intel) • \(currentArch)")

                HStack {
                    Text(l10n.t("about.github"))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    Spacer()
                    if let url = URL(string: "https://github.com/gazi-dis/memora") {
                        Link("github.com/gazi-dis/memora", destination: url)
                            .font(.system(size: 12, weight: .medium))
                    }
                }

                HStack {
                    Text(l10n.t("about.email"))
                        .font(.system(size: 12))
                        .foregroundColor(.secondary)
                    Spacer()
                    if let mailURL = URL(string: "mailto:gazidis60@gmail.com") {
                        Link("gazidis60@gmail.com", destination: mailURL)
                            .font(.system(size: 12, weight: .medium))
                    }
                }
            }
            .padding(14)
            .background(Color(NSColor.controlBackgroundColor))
            .cornerRadius(10)
            .padding(.horizontal, 20)

            Spacer(minLength: 4)
        }
        .padding(.vertical, 16)
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12))
                .foregroundColor(.secondary)
            Spacer()
            Text(value)
                .font(.system(size: 12, weight: .medium))
        }
    }
}

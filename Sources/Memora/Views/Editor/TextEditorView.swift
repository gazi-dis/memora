import SwiftUI

struct TextEditorView: View {
    let item: HistoryItem

    @ObservedObject private var l10n = LocalizationManager.shared
    @State private var text: String
    @State private var statusMessage: String?

    init(item: HistoryItem) {
        self.item = item
        self._text = State(initialValue: item.textContent ?? "")
    }

    private var lineCount: Int {
        text.isEmpty ? 0 : text.components(separatedBy: .newlines).count
    }

    var body: some View {
        VStack(spacing: 0) {
            // Toolbar
            HStack(spacing: 8) {
                Label(l10n.t("editor.text.title"), systemImage: "doc.text")
                    .font(.system(size: 13, weight: .semibold))

                Spacer()

                Button(l10n.t("editor.text.uppercase")) {
                    text = text.uppercased()
                }
                Button(l10n.t("editor.text.lowercase")) {
                    text = text.lowercased()
                }
                Button(l10n.t("editor.text.trim")) {
                    text = text.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                Button(l10n.t("editor.text.prettyJson")) {
                    formatJSON()
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color(NSColor.windowBackgroundColor))

            Divider()

            TextEditor(text: $text)
                .font(.system(size: 13.5, design: .monospaced))
                .padding(10)

            Divider()

            // Bottom Action Bar
            HStack(spacing: 12) {
                Text("\(text.count) \(l10n.t("editor.text.chars")) • \(lineCount) \(l10n.t("editor.text.lines"))")
                    .font(.system(size: 11.5))
                    .foregroundColor(.secondary)

                if let msg = statusMessage {
                    Text(msg)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.green)
                }

                Spacer()

                Button(l10n.t("editor.saveChanges")) {
                    HistoryStore.shared.updateTextItem(item, newText: text)
                    showStatus(l10n.t("editor.savedBanner"))
                }

                Button(l10n.t("editor.copyToClipboard")) {
                    HistoryStore.shared.copyTextToPasteboard(text)
                    showStatus(l10n.t("editor.copiedBanner"))
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
        }
    }

    private func formatJSON() {
        guard let data = text.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data),
              let pretty = try? JSONSerialization.data(withJSONObject: obj, options: [.prettyPrinted, .sortedKeys]),
              let formatted = String(data: pretty, encoding: .utf8) else {
            return
        }
        text = formatted
    }

    private func showStatus(_ message: String) {
        statusMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.0) {
            if statusMessage == message {
                statusMessage = nil
            }
        }
    }
}

import SwiftUI
import AppKit
import Carbon

struct ShortcutRecorderView: View {
    @Binding var shortcut: ShortcutConfig
    @ObservedObject private var l10n = LocalizationManager.shared
    @State private var isRecording = false

    var body: some View {
        Button {
            isRecording.toggle()
        } label: {
            Text(isRecording ? l10n.t("settings.shortcuts.pressKeys") : shortcut.displayString)
                .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                .frame(minWidth: 130)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(isRecording ? Color.accentColor.opacity(0.2) : Color(NSColor.controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(isRecording ? Color.accentColor : Color.primary.opacity(0.18), lineWidth: 1)
                )
                .cornerRadius(6)
        }
        .buttonStyle(.plain)
        .background(
            ShortcutKeyCaptureRepresentable(isRecording: $isRecording) { newConfig in
                shortcut = newConfig
            }
        )
        .help(l10n.t("settings.shortcuts.clickToRecord"))
    }
}

private struct ShortcutKeyCaptureRepresentable: NSViewRepresentable {
    @Binding var isRecording: Bool
    let onCaptured: (ShortcutConfig) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = KeyCaptureNSView()
        view.onCaptured = { config in
            onCaptured(config)
            DispatchQueue.main.async {
                isRecording = false
            }
        }
        view.onCancel = {
            DispatchQueue.main.async {
                isRecording = false
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {
        guard let view = nsView as? KeyCaptureNSView else { return }
        view.isListening = isRecording
        if isRecording {
            DispatchQueue.main.async {
                view.window?.makeFirstResponder(view)
            }
        }
    }
}

private final class KeyCaptureNSView: NSView {
    var isListening = false
    var onCaptured: ((ShortcutConfig) -> Void)?
    var onCancel: (() -> Void)?

    override var acceptsFirstResponder: Bool { isListening }

    override func keyDown(with event: NSEvent) {
        guard isListening else {
            super.keyDown(with: event)
            return
        }

        if event.keyCode == UInt16(kVK_Escape) {
            onCancel?()
            return
        }

        let mods = ShortcutConfig.carbonModifiers(from: event.modifierFlags)
        // Require at least one modifier key (Cmd, Option, Control, or Shift)
        guard mods != 0 else { return }

        let config = ShortcutConfig(keyCode: UInt32(event.keyCode), modifiers: mods)
        onCaptured?(config)
    }
}

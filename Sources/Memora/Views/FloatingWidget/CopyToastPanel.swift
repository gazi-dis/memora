import AppKit
import SwiftUI

final class CopyFeedbackManager {
    static let shared = CopyFeedbackManager()

    private var toastPanel: NSPanel?
    private var dismissWorkItem: DispatchWorkItem?

    private init() {}

    func notifyCopied(kind: HistoryItemKind, textPreview: String? = nil, image: NSImage? = nil) {
        DispatchQueue.main.async {
            let settings = AppSettings.shared
            let shouldNotify: Bool
            switch kind {
            case .text:
                shouldNotify = settings.notifyOnTextCopy
            case .image, .screenshot:
                shouldNotify = settings.notifyOnImageCopy
            }
            guard shouldNotify else { return }

            if settings.playCopySound {
                self.playSound()
            }

            if settings.showCopyPopup {
                self.showToast(kind: kind, textPreview: textPreview, image: image)
            }
        }
    }

    private func playSound() {
        if let sound = NSSound(named: NSSound.Name("Pop")) ?? NSSound(named: NSSound.Name("Tink")) {
            sound.stop()
            sound.play()
        } else {
            NSSound.beep()
        }
    }

    private func showToast(kind: HistoryItemKind, textPreview: String?, image: NSImage?) {
        dismissWorkItem?.cancel()

        let panelSize = NSSize(width: 310, height: image != nil ? 86 : 68)
        let panel: NSPanel
        if let existing = toastPanel {
            panel = existing
        } else {
            let newPanel = NSPanel(
                contentRect: NSRect(origin: .zero, size: panelSize),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            newPanel.isFloatingPanel = true
            newPanel.level = .statusBar
            newPanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            newPanel.backgroundColor = .clear
            newPanel.isOpaque = false
            newPanel.hasShadow = true
            newPanel.ignoresMouseEvents = false
            self.toastPanel = newPanel
            panel = newPanel
        }

        let toastView = CopyToastView(
            kind: kind,
            textPreview: textPreview,
            image: image,
            onTap: { [weak self] in
                self?.hideToastImmediately()
                if let latest = HistoryStore.shared.items.first {
                    EditorWindowController.shared.open(item: latest)
                }
            },
            onDismiss: { [weak self] in
                self?.hideToastImmediately()
            }
        )

        let hosting = NSHostingView(rootView: toastView)
        hosting.frame = NSRect(origin: .zero, size: panelSize)
        panel.setContentSize(panelSize)
        panel.contentView = hosting

        let screen = NSScreen.screens.first(where: { NSMouseInRect(NSEvent.mouseLocation, $0.frame, false) }) ?? NSScreen.main
        if let screen = screen {
            let visible = screen.visibleFrame
            let x = visible.maxX - panelSize.width - 16
            let y = visible.maxY - panelSize.height - 16
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }

        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            panel.animator().alphaValue = 1
        }

        let work = DispatchWorkItem { [weak self] in
            self?.fadeOutToast()
        }
        dismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: work)
    }

    private func fadeOutToast() {
        guard let panel = toastPanel, panel.isVisible else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.25
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak panel] in
            panel?.orderOut(nil)
        })
    }

    private func hideToastImmediately() {
        dismissWorkItem?.cancel()
        toastPanel?.orderOut(nil)
    }
}

private struct CopyToastView: View {
    let kind: HistoryItemKind
    let textPreview: String?
    let image: NSImage?
    let onTap: () -> Void
    let onDismiss: () -> Void

    @ObservedObject private var l10n = LocalizationManager.shared

    private var titleText: String {
        switch kind {
        case .text: return l10n.t("toast.copiedText")
        case .image: return l10n.t("toast.copiedImage")
        case .screenshot: return l10n.t("toast.copiedScreenshot")
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            if let img = image {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 62, height: 54)
                    .clipped()
                    .cornerRadius(7)
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(Color.primary.opacity(0.15), lineWidth: 1)
                    )
            } else {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 22))
                    .foregroundColor(.green)
                    .frame(width: 34, height: 34)
                    .background(Color.green.opacity(0.14))
                    .cornerRadius(8)
            }

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Image(systemName: kind == .text ? "doc.on.clipboard.fill" : "photo.fill")
                        .font(.system(size: 10.5))
                        .foregroundColor(.accentColor)
                    Text(titleText)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(.primary)
                }

                if let preview = textPreview, !preview.isEmpty {
                    Text(preview.replacingOccurrences(of: "\n", with: " "))
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                } else if let img = image {
                    let w = Int(img.size.width)
                    let h = Int(img.size.height)
                    Text("\(w) × \(h) px")
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                }
            }

            Spacer(minLength: 4)

            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.secondary)
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color(NSColor.windowBackgroundColor).opacity(0.95))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(Color.primary.opacity(0.14), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            onTap()
        }
    }
}

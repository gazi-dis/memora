import SwiftUI

enum WidgetFilter: String, CaseIterable {
    case all
    case text
    case visual
    case pinned
}

struct FloatingWidgetView: View {
    @ObservedObject private var store = HistoryStore.shared
    @ObservedObject private var l10n = LocalizationManager.shared
    @ObservedObject private var settings = AppSettings.shared

    @State private var searchText = ""
    @State private var selectedFilter: WidgetFilter = .all
    @State private var copiedItemID: UUID?

    let onClose: () -> Void

    private var filteredItems: [HistoryItem] {
        store.items.filter { item in
            let matchesFilter: Bool
            switch selectedFilter {
            case .all:
                matchesFilter = true
            case .text:
                matchesFilter = item.kind == .text
            case .visual:
                matchesFilter = item.isVisual
            case .pinned:
                matchesFilter = item.isPinned
            }
            guard matchesFilter else { return false }

            if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return true
            }
            let query = searchText.lowercased()
            let textMatch = item.textContent?.lowercased().contains(query) ?? false
            let appMatch = item.sourceApp?.lowercased().contains(query) ?? false
            let kindMatch = item.kind.rawValue.lowercased().contains(query)
            return textMatch || appMatch || kindMatch
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)

                TextField(l10n.t("widget.searchPlaceholder"), text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14))

                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                Divider()
                    .frame(height: 18)

                Button {
                    onClose()
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                        ScreenshotWatcher.shared.captureAreaScreenshot()
                    }
                } label: {
                    Image(systemName: "camera.viewfinder")
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
                .help(l10n.t("menu.captureArea"))

                Button {
                    onClose()
                    AppDelegate.shared?.openSettings()
                } label: {
                    Image(systemName: "gearshape")
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
                .help(l10n.t("menu.settings"))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider()

            // Filter Bar
            HStack(spacing: 6) {
                filterChip(.all, title: l10n.t("widget.filter.all"), icon: "tray.full")
                filterChip(.text, title: l10n.t("widget.filter.text"), icon: "doc.text")
                filterChip(.visual, title: l10n.t("widget.filter.visual"), icon: "photo.on.rectangle")
                filterChip(.pinned, title: l10n.t("widget.filter.pinned"), icon: "pin.fill")
                Spacer()
                Text(settings.toggleWidgetShortcut.displayString)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.08))
                    .cornerRadius(4)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            Divider()

            // List
            if filteredItems.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "clipboard")
                        .font(.system(size: 36))
                        .foregroundColor(.secondary.opacity(0.6))
                    Text(l10n.t("widget.empty"))
                        .font(.system(size: 13))
                        .foregroundColor(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 32)
                    Spacer()
                }
            } else {
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(filteredItems) { item in
                            HistoryItemCard(
                                item: item,
                                isCopied: copiedItemID == item.id,
                                onCopy: {
                                    store.copyToPasteboard(item)
                                    copiedItemID = item.id
                                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                        if copiedItemID == item.id {
                                            copiedItemID = nil
                                        }
                                    }
                                },
                                onEdit: {
                                    onClose()
                                    EditorWindowController.shared.open(item: item)
                                },
                                onTogglePin: {
                                    store.togglePin(item)
                                },
                                onDelete: {
                                    store.delete(item)
                                }
                            )
                        }
                    }
                    .padding(12)
                }
            }

            Divider()

            // Footer
            HStack {
                Text("\(filteredItems.count) \(l10n.t("widget.itemsCount"))")
                    .font(.system(size: 11))
                    .foregroundColor(.secondary)
                Spacer()
                Button(l10n.t("widget.clearUnpinned")) {
                    store.clearUnpinned()
                }
                .buttonStyle(.plain)
                .font(.system(size: 11))
                .foregroundColor(.secondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
        }
        .background(Color(NSColor.windowBackgroundColor).opacity(0.75))
    }

    private func filterChip(_ filter: WidgetFilter, title: String, icon: String) -> some View {
        let selected = selectedFilter == filter
        return Button {
            selectedFilter = filter
        } label: {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 11))
                Text(title)
                    .font(.system(size: 11, weight: selected ? .semibold : .regular))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(selected ? Color.accentColor.opacity(0.22) : Color.primary.opacity(0.06))
            .foregroundColor(selected ? .accentColor : .primary)
            .cornerRadius(7)
        }
        .buttonStyle(.plain)
    }
}

private struct HistoryItemCard: View {
    let item: HistoryItem
    let isCopied: Bool
    let onCopy: () -> Void
    let onEdit: () -> Void
    let onTogglePin: () -> Void
    let onDelete: () -> Void

    @ObservedObject private var l10n = LocalizationManager.shared
    @State private var isHovered = false

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if item.isVisual, let nsImage = HistoryStore.shared.loadImage(for: item) {
                Image(nsImage: nsImage)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 124, height: 84)
                    .clipped()
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.primary.opacity(0.14), lineWidth: 1)
                    )
            } else {
                Image(systemName: "doc.text.fill")
                    .font(.system(size: 16))
                    .foregroundColor(.accentColor)
                    .frame(width: 32, height: 32)
                    .background(Color.accentColor.opacity(0.12))
                    .cornerRadius(7)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.previewTitle)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(2)
                    .foregroundColor(.primary)

                HStack(spacing: 6) {
                    if item.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.system(size: 9))
                            .foregroundColor(.orange)
                    }
                    if item.kind == .screenshot {
                        Text("Screenshot")
                            .font(.system(size: 10, weight: .medium))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.purple.opacity(0.18))
                            .foregroundColor(.purple)
                            .cornerRadius(4)
                    } else if item.kind == .image {
                        Text("Image")
                            .font(.system(size: 10, weight: .medium))
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.blue.opacity(0.18))
                            .foregroundColor(.blue)
                            .cornerRadius(4)
                    }
                    if let source = item.sourceApp {
                        Text(source)
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }
                    Text("•")
                        .font(.system(size: 10))
                        .foregroundColor(.secondary)
                    Text(item.updatedAt, style: .relative)
                        .font(.system(size: 10.5))
                        .foregroundColor(.secondary)
                }
            }

            Spacer(minLength: 4)

            if isCopied {
                Text(l10n.t("widget.copied"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.green)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.green.opacity(0.15))
                    .cornerRadius(6)
            } else if isHovered {
                HStack(spacing: 4) {
                    iconAction("doc.on.doc", help: l10n.t("widget.copy"), action: onCopy)
                    iconAction("pencil", help: l10n.t("widget.edit"), action: onEdit)
                    iconAction(item.isPinned ? "pin.slash" : "pin", help: item.isPinned ? l10n.t("widget.unpin") : l10n.t("widget.pin"), action: onTogglePin)
                    iconAction("trash", help: l10n.t("widget.delete"), action: onDelete)
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isHovered ? Color.primary.opacity(0.09) : Color.primary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(item.isPinned ? Color.orange.opacity(0.35) : Color.primary.opacity(0.06), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovered = hovering
        }
        .onTapGesture(count: 2) {
            onEdit()
        }
        .onTapGesture(count: 1) {
            onCopy()
        }
    }

    private func iconAction(_ systemName: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 12))
                .frame(width: 24, height: 24)
                .background(Color.primary.opacity(0.08))
                .cornerRadius(5)
        }
        .buttonStyle(.plain)
        .help(help)
    }
}

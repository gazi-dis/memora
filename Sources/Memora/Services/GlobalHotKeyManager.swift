import Foundation
import Carbon

final class GlobalHotKeyManager {
    static let shared = GlobalHotKeyManager()

    var onToggleWidget: (() -> Void)?
    var onCaptureScreenshot: (() -> Void)?
    var onOpenEditor: (() -> Void)?

    private var hotKeyRefs: [EventHotKeyRef?] = []
    private var eventHandlerRef: EventHandlerRef?

    private enum HotKeyID: UInt32 {
        case toggleWidget = 1
        case captureScreenshot = 2
        case openEditor = 3
    }

    private init() {
        installHandler()
    }

    deinit {
        unregisterAll()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
        }
    }

    func reregisterAll() {
        unregisterAll()
        let settings = AppSettings.shared
        register(shortcut: settings.toggleWidgetShortcut, id: HotKeyID.toggleWidget.rawValue)
        register(shortcut: settings.captureScreenshotShortcut, id: HotKeyID.captureScreenshot.rawValue)
        register(shortcut: settings.openEditorShortcut, id: HotKeyID.openEditor.rawValue)
    }

    func unregisterAll() {
        for ref in hotKeyRefs {
            if let ref = ref {
                UnregisterEventHotKey(ref)
            }
        }
        hotKeyRefs.removeAll()
    }

    private func register(shortcut: ShortcutConfig, id: UInt32) {
        var hotKeyRef: EventHotKeyRef?
        let signature = OSType(0x4D454D52) // 'MEMR'
        let hotKeyID = EventHotKeyID(signature: signature, id: id)

        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if status == noErr, let ref = hotKeyRef {
            hotKeyRefs.append(ref)
        }
    }

    private func installHandler() {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let callback: EventHandlerUPP = { _, event, _ -> OSStatus in
            var hotKeyID = EventHotKeyID()
            let err = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard err == noErr else { return err }

            DispatchQueue.main.async {
                switch hotKeyID.id {
                case HotKeyID.toggleWidget.rawValue:
                    GlobalHotKeyManager.shared.onToggleWidget?()
                case HotKeyID.captureScreenshot.rawValue:
                    GlobalHotKeyManager.shared.onCaptureScreenshot?()
                case HotKeyID.openEditor.rawValue:
                    GlobalHotKeyManager.shared.onOpenEditor?()
                default:
                    break
                }
            }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventSpec,
            nil,
            &eventHandlerRef
        )
    }
}

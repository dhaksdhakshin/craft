import AppKit
import Carbon

final class HotkeyManager {
    static let shared = HotkeyManager()

    var onColorPicker: (() -> Void)?
    var onTextExtractor: (() -> Void)?
    var onScreenRuler: (() -> Void)?
    var onZoomIn: (() -> Void)?
    var onZoomOut: (() -> Void)?
    var onAlwaysOnTop: (() -> Void)?
    var onCropAndLock: (() -> Void)?
    var onCycleZones: (() -> Void)?

    private var colorHotKey: EventHotKeyRef?
    private var textHotKey: EventHotKeyRef?
    private var rulerHotKey: EventHotKeyRef?
    private var zoomInHotKey: EventHotKeyRef?
    private var zoomOutHotKey: EventHotKeyRef?
    private var alwaysOnTopHotKey: EventHotKeyRef?
    private var cropAndLockHotKey: EventHotKeyRef?
    private var cycleZonesHotKey: EventHotKeyRef?
    private var cycleZonesAlternateHotKey: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?

    var hasAccessibility: Bool { true }

    func requestAccessibilityIfNeeded() {}

    func start() {
        stop()
        installHandler()
        registerHotKey(keyCode: UInt32(kVK_ANSI_C), id: 1, storage: &colorHotKey)
        registerHotKey(keyCode: UInt32(kVK_ANSI_T), id: 2, storage: &textHotKey)
        registerHotKey(keyCode: UInt32(kVK_ANSI_R), id: 3, storage: &rulerHotKey)
        registerHotKey(keyCode: UInt32(kVK_ANSI_Equal), id: 4, storage: &zoomInHotKey)
        registerHotKey(keyCode: UInt32(kVK_ANSI_Minus), id: 5, storage: &zoomOutHotKey)
        registerHotKey(keyCode: UInt32(kVK_ANSI_W), id: 6, storage: &alwaysOnTopHotKey)
        // ⌘⌃⇧T for Crop and Lock
        registerHotKey(keyCode: UInt32(kVK_ANSI_T), id: 7, modifiers: UInt32(cmdKey | controlKey | shiftKey), storage: &cropAndLockHotKey)
        registerHotKey(keyCode: UInt32(kVK_ANSI_Z), id: 8, storage: &cycleZonesHotKey)
        registerHotKey(keyCode: UInt32(kVK_ANSI_Z), id: 9, modifiers: UInt32(cmdKey | optionKey | controlKey), storage: &cycleZonesAlternateHotKey)
    }

    func stop() {
        if let colorHotKey {
            UnregisterEventHotKey(colorHotKey)
            self.colorHotKey = nil
        }
        if let textHotKey {
            UnregisterEventHotKey(textHotKey)
            self.textHotKey = nil
        }
        if let rulerHotKey {
            UnregisterEventHotKey(rulerHotKey)
            self.rulerHotKey = nil
        }
        if let zoomInHotKey {
            UnregisterEventHotKey(zoomInHotKey)
            self.zoomInHotKey = nil
        }
        if let zoomOutHotKey {
            UnregisterEventHotKey(zoomOutHotKey)
            self.zoomOutHotKey = nil
        }
        if let alwaysOnTopHotKey {
            UnregisterEventHotKey(alwaysOnTopHotKey)
            self.alwaysOnTopHotKey = nil
        }
        if let cropAndLockHotKey {
            UnregisterEventHotKey(cropAndLockHotKey)
            self.cropAndLockHotKey = nil
        }
        if let cycleZonesHotKey {
            UnregisterEventHotKey(cycleZonesHotKey)
            self.cycleZonesHotKey = nil
        }
        if let cycleZonesAlternateHotKey {
            UnregisterEventHotKey(cycleZonesAlternateHotKey)
            self.cycleZonesAlternateHotKey = nil
        }
        if let eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }

    private func installHandler() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let callback: EventHandlerUPP = { _, event, _ in
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )

            guard status == noErr else { return noErr }
            DispatchQueue.main.async {
                switch hotKeyID.id {
                case 1:
                    HotkeyManager.shared.onColorPicker?()
                case 2:
                    HotkeyManager.shared.onTextExtractor?()
                case 3:
                    HotkeyManager.shared.onScreenRuler?()
                case 4:
                    HotkeyManager.shared.onZoomIn?()
                case 5:
                    HotkeyManager.shared.onZoomOut?()
                case 6:
                    HotkeyManager.shared.onAlwaysOnTop?()
                case 7:
                    HotkeyManager.shared.onCropAndLock?()
                case 8, 9:
                    HotkeyManager.shared.onCycleZones?()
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
            &eventType,
            nil,
            &eventHandler
        )
    }

    private func registerHotKey(keyCode: UInt32, id: UInt32, storage: inout EventHotKeyRef?) {
        registerHotKey(keyCode: keyCode, id: id, modifiers: UInt32(cmdKey | optionKey), storage: &storage)
    }

    private func registerHotKey(keyCode: UInt32, id: UInt32, modifiers: UInt32, storage: inout EventHotKeyRef?) {
        let hotKeyID = EventHotKeyID(signature: Self.signature("CRFT"), id: id)
        RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &storage
        )
    }

    private static func signature(_ string: String) -> OSType {
        string.utf8.reduce(0) { ($0 << 8) + OSType($1) }
    }
}

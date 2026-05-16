import AppKit
import Combine

@MainActor
final class GlobalToolController: ObservableObject {
    static let shared = GlobalToolController()

    enum ActiveMode: String {
        case colorPicker = "Color Picker"
        case textExtractor = "Text Extractor"
        case screenRuler = "Screen Ruler"
        case zoomIt = "ZoomIt"
        case alwaysOnTop = "Always On Top"
    }

    @Published private(set) var activeMode: ActiveMode?

    private var colorPickerEnabled = false
    private var textExtractorEnabled = false
    private var screenRulerEnabled = false
    private var zoomItEnabled = false
    private var alwaysOnTopEnabled = false
    private var cropAndLockEnabled = false
    private var fancyZonesEnabled = false
    private var colorPickerOverlay: ColorPickerOverlay?
    private var ocrOverlay: OCRSelectionOverlay?
    private var screenRulerOverlay: ScreenRulerOverlay?
    private var zoomItOverlay: ZoomItOverlay?

    private init() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.cancelActiveOverlays()
            }
        }
        HotkeyManager.shared.onColorPicker = { [weak self] in
            Task { @MainActor in self?.startColorPicker() }
        }
        HotkeyManager.shared.onTextExtractor = { [weak self] in
            Task { @MainActor in self?.startTextExtractor() }
        }
        HotkeyManager.shared.onScreenRuler = { [weak self] in
            Task { @MainActor in self?.startScreenRuler() }
        }
        HotkeyManager.shared.onZoomIn = { [weak self] in
            Task { @MainActor in self?.zoomIn() }
        }
        HotkeyManager.shared.onZoomOut = { [weak self] in
            Task { @MainActor in self?.zoomOut() }
        }
        HotkeyManager.shared.onAlwaysOnTop = { [weak self] in
            Task { @MainActor in self?.toggleAlwaysOnTop() }
        }
        HotkeyManager.shared.onCropAndLock = { [weak self] in
            Task { @MainActor in self?.startCropAndLock() }
        }
        HotkeyManager.shared.onCycleZones = {
            Task { @MainActor in
                FancyZonesService.shared.cycleLayout()
            }
        }
        HotkeyManager.shared.start()
    }

    func setColorPickerEnabled(_ enabled: Bool) {
        colorPickerEnabled = enabled
        if !enabled {
            colorPickerOverlay?.cancel()
            colorPickerOverlay = nil
            ColorResultPanel.shared.orderOut(nil)
        }
    }

    func setTextExtractorEnabled(_ enabled: Bool) {
        textExtractorEnabled = enabled
        if !enabled {
            ocrOverlay?.cancel()
            ocrOverlay = nil
            TextResultPanel.shared.orderOut(nil)
        }
    }

    func setScreenRulerEnabled(_ enabled: Bool) {
        screenRulerEnabled = enabled
        if !enabled {
            screenRulerOverlay?.cancel()
            screenRulerOverlay = nil
        }
    }

    func setZoomItEnabled(_ enabled: Bool) {
        zoomItEnabled = enabled
        if !enabled {
            zoomItOverlay?.cancel()
            zoomItOverlay = nil
        }
    }

    func setAlwaysOnTopEnabled(_ enabled: Bool) {
        alwaysOnTopEnabled = enabled
        if !enabled {
            AlwaysOnTopManager.shared.unpinAll()
            AlwaysOnTopPickerWindow.shared?.dismiss()
        }
    }

    func setCropAndLockEnabled(_ enabled: Bool) {
        cropAndLockEnabled = enabled
    }

    func setFancyZonesEnabled(_ enabled: Bool) {
        fancyZonesEnabled = enabled
        FancyZonesOverlay.shared.isEnabled = enabled
        FancyZonesDragMonitor.shared.isEnabled = enabled
    }

    func startColorPicker() {
        guard colorPickerEnabled else { return }
        if colorPickerOverlay != nil {
            cancelActiveOverlays()
            return
        }
        PermissionService.shared.refresh()
        guard PermissionService.shared.hasScreenRecording else {
            PermissionService.shared.requestScreenRecordingPrompt()
            return
        }

        colorPickerOverlay?.cancel()
        let overlay = ColorPickerOverlay()
        colorPickerOverlay = overlay
        activeMode = .colorPicker
        overlay.onColorPicked = { [weak self] color, position in
            let hex = color.hexString
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(hex, forType: .string)
            ColorResultPanel.shared.show(color: color, near: position)
            self?.colorPickerOverlay = nil
            self?.activeMode = nil
        }
        overlay.onCancel = { [weak self] in
            self?.colorPickerOverlay = nil
            self?.activeMode = nil
        }
        overlay.show()
    }

    func startTextExtractor() {
        guard textExtractorEnabled else { return }
        if ocrOverlay != nil {
            cancelActiveOverlays()
            return
        }
        PermissionService.shared.refresh()
        guard PermissionService.shared.hasScreenRecording else {
            PermissionService.shared.requestScreenRecordingPrompt()
            return
        }

        ocrOverlay?.cancel()
        let overlay = OCRSelectionOverlay()
        ocrOverlay = overlay
        activeMode = .textExtractor
        overlay.onRegionSelected = { [weak self] rect in
            self?.ocrOverlay = nil
            self?.activeMode = nil
            Task {
                do {
                    // Wait for overlay windows to fully dismiss before capturing
                    try await Task.sleep(nanoseconds: 150_000_000)
                    let image = try await ScreenCaptureService.shared.capture(region: rect)
                    let text = try await OCRService.shared.recognizeText(in: image)
                    await MainActor.run {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                        TextResultPanel.shared.show(text: text)
                    }
                } catch {
                    await MainActor.run {
                        TextResultPanel.shared.show(text: "")
                    }
                }
            }
        }
        overlay.onCancel = { [weak self] in
            self?.ocrOverlay = nil
            self?.activeMode = nil
        }
        overlay.show()
    }

    func cancelActiveOverlays() {
        colorPickerOverlay?.cancel()
        colorPickerOverlay = nil
        ocrOverlay?.cancel()
        ocrOverlay = nil
        screenRulerOverlay?.cancel()
        screenRulerOverlay = nil
        zoomItOverlay?.cancel()
        zoomItOverlay = nil
        activeMode = nil
    }

    func startScreenRuler() {
        guard screenRulerEnabled else { return }
        if screenRulerOverlay != nil {
            cancelActiveOverlays()
            return
        }
        PermissionService.shared.refresh()
        guard PermissionService.shared.hasScreenRecording else {
            PermissionService.shared.requestScreenRecordingPrompt()
            return
        }

        let overlay = ScreenRulerOverlay()
        screenRulerOverlay = overlay
        activeMode = .screenRuler
        overlay.onCancel = { [weak self] in
            self?.screenRulerOverlay = nil
            self?.activeMode = nil
        }
        overlay.show()
    }

    func zoomIn() {
        guard zoomItEnabled else { return }
        PermissionService.shared.refresh()
        guard PermissionService.shared.hasScreenRecording else {
            PermissionService.shared.requestScreenRecordingPrompt()
            return
        }
        if let overlay = zoomItOverlay {
            overlay.zoomIn()
            return
        }
        let overlay = ZoomItOverlay()
        zoomItOverlay = overlay
        activeMode = .zoomIt
        overlay.onCancel = { [weak self] in
            self?.zoomItOverlay = nil
            self?.activeMode = nil
        }
        overlay.show(initialMousePosition: NSEvent.mouseLocation)
    }

    func zoomOut() {
        guard zoomItEnabled else { return }
        guard let overlay = zoomItOverlay else { return }
        overlay.zoomOut()
    }

    func toggleAlwaysOnTop() {
        guard alwaysOnTopEnabled else { return }
        PermissionService.shared.refresh()
        guard PermissionService.shared.hasAccessibility else {
            PermissionService.shared.requestAccessibilityPrompt()
            return
        }
        if AlwaysOnTopManager.shared.mode == .mirror,
           !PermissionService.shared.hasScreenRecording {
            PermissionService.shared.requestScreenRecordingPrompt()
            return
        }

        // If picker is already up, dismiss it.
        if let existing = AlwaysOnTopPickerWindow.shared {
            existing.dismiss()
            return
        }

        // If a pinned window is frontmost, unpin it.
        if AlwaysOnTopManager.shared.unpinFrontmost() {
            return
        }

        // Otherwise show the picker.
        let picker = AlwaysOnTopPickerWindow()
        AlwaysOnTopPickerWindow.shared = picker
        picker.onPick = { window in
            AlwaysOnTopManager.shared.togglePin(for: window)
        }
        picker.present()
    }

    func startCropAndLock() {
        guard cropAndLockEnabled else { return }
        PermissionService.shared.refresh()
        guard PermissionService.shared.hasScreenRecording else {
            PermissionService.shared.requestScreenRecordingPrompt()
            return
        }

        let overlay = CropAndLockOverlay()
        overlay.onCancel = { /* no-op, thumbnails are self-managing */ }
        overlay.show()
    }
}

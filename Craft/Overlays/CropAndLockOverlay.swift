import AppKit
import SwiftUI
@preconcurrency import ScreenCaptureKit

// MARK: - Crop And Lock Coordinator

@MainActor
final class CropAndLockOverlay {
    var onCancel: (() -> Void)?

    private var pickerWindow: AlwaysOnTopPickerWindow?

    func show() {
        // Show window picker first
        let picker = AlwaysOnTopPickerWindow()
        pickerWindow = picker
        picker.onPick = { [weak self] window in
            picker.dismiss()
            self?.pickerWindow = nil
            self?.showCropSelection(for: window)
        }
        picker.present()
    }

    func cancel() {
        pickerWindow?.dismiss()
        pickerWindow = nil
        onCancel?()
    }

    // MARK: - Crop selection

    private func showCropSelection(for window: WindowInfo) {
        let cropOverlay = CropSelectionOverlay(targetWindow: window)
        cropOverlay.onRegionSelected = { [weak self] region in
            self?.createThumbnail(for: window, cropRegion: region)
        }
        cropOverlay.onCancel = { [weak self] in
            self?.onCancel?()
        }
        cropOverlay.show()
    }

    private func createThumbnail(for window: WindowInfo, cropRegion: CGRect) {
        let thumbnail = CropThumbnailWindow(source: window, cropRegion: cropRegion)
        thumbnail.orderFrontRegardless()
        // Thumbnail is self-managing — it stays open until user closes it
        onCancel?()
    }
}

// MARK: - Crop Selection Overlay

/// Shows a dimmed overlay over the target window for the user to drag-select a crop region.
final class CropSelectionOverlay {
    var onRegionSelected: ((CGRect) -> Void)?
    var onCancel: (() -> Void)?

    private let targetWindow: WindowInfo
    private var overlayWindow: NSPanel?
    private var localKeyMonitor: Any?
    private var globalKeyMonitor: Any?

    init(targetWindow: WindowInfo) {
        self.targetWindow = targetWindow
    }

    func show() {
        // Convert target window's Quartz frame to AppKit coordinates
        let mainHeight = NSScreen.screens.map { $0.frame.maxY }.max() ?? 0
        let appKitFrame = NSRect(
            x: targetWindow.frame.minX,
            y: mainHeight - targetWindow.frame.maxY,
            width: targetWindow.frame.width,
            height: targetWindow.frame.height
        )

        let panel = NSPanel(
            contentRect: appKitFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let view = CropSelectionView(frame: NSRect(origin: .zero, size: appKitFrame.size))
        view.targetQuartzFrame = targetWindow.frame
        view.onSelection = { [weak self] region in
            self?.cleanup()
            self?.onRegionSelected?(region)
        }
        view.onCancel = { [weak self] in
            self?.cleanup()
            self?.onCancel?()
        }
        panel.contentView = view
        panel.setFrame(appKitFrame, display: true)
        panel.makeKeyAndOrderFront(nil)
        panel.makeFirstResponder(view)
        overlayWindow = panel

        NSCursor.crosshair.push()
        installEscapeMonitors()
    }

    private func cleanup() {
        overlayWindow?.close()
        overlayWindow = nil
        NSCursor.pop()
        if let m = localKeyMonitor { NSEvent.removeMonitor(m); localKeyMonitor = nil }
        if let m = globalKeyMonitor { NSEvent.removeMonitor(m); globalKeyMonitor = nil }
    }

    private func installEscapeMonitors() {
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { self?.cleanup(); self?.onCancel?(); return nil }
            return event
        }
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { Task { @MainActor in self?.cleanup(); self?.onCancel?() } }
        }
    }
}

// MARK: - Crop Selection View

private final class CropSelectionView: NSView {
    var onSelection: ((CGRect) -> Void)?
    var onCancel: (() -> Void)?
    var targetQuartzFrame: CGRect = .zero

    private var startPoint: NSPoint?
    private var currentRect: NSRect = .zero

    override var acceptsFirstResponder: Bool { true }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { onCancel?() }
    }

    override func mouseDown(with event: NSEvent) {
        startPoint = convert(event.locationInWindow, from: nil)
        currentRect = .zero
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = startPoint else { return }
        let cur = convert(event.locationInWindow, from: nil)
        currentRect = NSRect(
            x: min(start.x, cur.x), y: min(start.y, cur.y),
            width: abs(cur.x - start.x), height: abs(cur.y - start.y)
        )
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard currentRect.width > 10, currentRect.height > 10 else {
            onCancel?()
            return
        }
        // Convert local rect to a crop region relative to the target window's Quartz frame.
        // Local origin is bottom-left of the overlay (which matches the window's AppKit frame).
        // We need to express the crop as (x, y) from the window's top-left corner.
        let cropX = currentRect.minX
        let cropY = bounds.height - currentRect.maxY  // flip to top-left origin
        let cropRect = CGRect(x: cropX, y: cropY, width: currentRect.width, height: currentRect.height)
        onSelection?(cropRect)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.4).setFill()
        bounds.fill()

        // Instruction
        let text = "Drag to select crop region • Esc to cancel"
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12, weight: .medium),
            .foregroundColor: NSColor.white.withAlphaComponent(0.9)
        ]
        let str = NSAttributedString(string: text, attributes: attrs)
        let size = str.size()
        let textRect = NSRect(x: (bounds.width - size.width) / 2 - 12, y: bounds.height - size.height - 28, width: size.width + 24, height: size.height + 12)
        NSColor.black.withAlphaComponent(0.6).setFill()
        NSBezierPath(roundedRect: textRect, xRadius: 6, yRadius: 6).fill()
        str.draw(at: NSPoint(x: textRect.minX + 12, y: textRect.minY + 6))

        guard !currentRect.isEmpty else { return }

        NSGraphicsContext.current?.cgContext.clear(currentRect)
        NSColor.systemBlue.setStroke()
        let path = NSBezierPath(rect: currentRect)
        path.lineWidth = 2
        path.stroke()
    }
}

// MARK: - Live Thumbnail Window

final class CropThumbnailWindow: NSPanel {
    private let source: WindowInfo
    private let cropRegion: CGRect  // relative to window's top-left, in points
    private let thumbnailView: CropThumbnailView
    private var stream: SCStream?
    private var streamOutput: CropStreamOutput?

    init(source: WindowInfo, cropRegion: CGRect) {
        self.source = source
        self.cropRegion = cropRegion

        let thumbSize = NSSize(width: cropRegion.width, height: cropRegion.height)
        thumbnailView = CropThumbnailView(frame: NSRect(origin: .zero, size: thumbSize))

        super.init(
            contentRect: NSRect(x: 200, y: 200, width: thumbSize.width, height: thumbSize.height),
            styleMask: [.borderless, .nonactivatingPanel, .resizable, .closable],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        level = .floating
        hasShadow = true
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        contentView = thumbnailView

        // Position near center of screen
        if let screen = NSScreen.main {
            let origin = NSPoint(
                x: screen.frame.maxX - thumbSize.width - 40,
                y: screen.frame.maxY - thumbSize.height - 80
            )
            setFrameOrigin(origin)
        }

        startCapture()
    }

    deinit {
        Task { [stream] in
            try? await stream?.stopCapture()
        }
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func close() {
        Task { [stream] in
            try? await stream?.stopCapture()
        }
        super.close()
    }

    // MARK: - Capture

    private func startCapture() {
        Task { [weak self] in
            guard let self else { return }
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                guard let scWindow = content.windows.first(where: { $0.windowID == self.source.id }) else { return }

                let filter = SCContentFilter(desktopIndependentWindow: scWindow)
                let config = SCStreamConfiguration()
                // Capture at 2x for retina
                config.width = Int(self.source.frame.width * 2)
                config.height = Int(self.source.frame.height * 2)
                config.minimumFrameInterval = CMTime(value: 1, timescale: 30)
                config.pixelFormat = kCVPixelFormatType_32BGRA
                config.queueDepth = 3
                config.showsCursor = false
                // Crop to the selected region (in source coordinates, scaled to capture resolution)
                let scale: CGFloat = 2.0
                config.sourceRect = CGRect(
                    x: self.cropRegion.minX * scale,
                    y: self.cropRegion.minY * scale,
                    width: self.cropRegion.width * scale,
                    height: self.cropRegion.height * scale
                )
                config.width = Int(self.cropRegion.width * scale)
                config.height = Int(self.cropRegion.height * scale)

                let stream = SCStream(filter: filter, configuration: config, delegate: nil)
                let output = CropStreamOutput { [weak self] image in
                    Task { @MainActor in
                        self?.thumbnailView.update(image: image)
                    }
                }
                try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: .main)
                try await stream.startCapture()
                await MainActor.run {
                    self.stream = stream
                    self.streamOutput = output
                }
            } catch {
                await MainActor.run { self.close() }
            }
        }
    }
}

// MARK: - Stream output

private final class CropStreamOutput: NSObject, SCStreamOutput, @unchecked Sendable {
    private let onFrame: (CGImage) -> Void

    init(onFrame: @escaping (CGImage) -> Void) {
        self.onFrame = onFrame
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, sampleBuffer.isValid,
              let imageBuffer = sampleBuffer.imageBuffer else { return }
        let ciImage = CIImage(cvPixelBuffer: imageBuffer)
        let context = CIContext()
        guard let cgImage = context.createCGImage(ciImage, from: ciImage.extent) else { return }
        onFrame(cgImage)
    }
}

// MARK: - Thumbnail view

private final class CropThumbnailView: NSView {
    private var image: CGImage?

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.cornerRadius = 8
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(image: CGImage) {
        self.image = image
        needsDisplay = true
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        NSColor.black.setFill()
        bounds.fill()

        if let image {
            ctx.interpolationQuality = .high
            ctx.draw(image, in: bounds)
        }

        // Subtle border
        NSColor.white.withAlphaComponent(0.2).setStroke()
        let border = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
        border.lineWidth = 1
        border.stroke()
    }
}

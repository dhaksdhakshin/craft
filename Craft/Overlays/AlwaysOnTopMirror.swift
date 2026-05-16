import AppKit
@preconcurrency import ScreenCaptureKit

/// A floating window that mirrors another app's window. Lives above everything
/// (including full-screen apps) and forwards drag-on-titlebar to move the source.
final class AlwaysOnTopMirrorWindow: NSPanel {
    let source: WindowInfo
    private let mirrorView: AlwaysOnTopMirrorView
    private var stream: SCStream?
    private var streamOutput: MirrorStreamOutput?
    private var refreshTimer: Timer?

    init(source: WindowInfo) {
        self.source = source
        self.mirrorView = AlwaysOnTopMirrorView(frame: NSRect(origin: .zero, size: source.frame.size), source: source)

        super.init(
            contentRect: appKitFrame(from: source.frame),
            styleMask: [.borderless, .nonactivatingPanel, .resizable],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        level = .screenSaver
        sharingType = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        contentView = mirrorView
        mirrorView.mirrorPanel = self

        startCapture()
    }

    deinit {
        Task { [stream] in
            try? await stream?.stopCapture()
        }
        refreshTimer?.invalidate()
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Reposition periodically to follow the underlying window if it moves elsewhere.
    func startTracking() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.syncFrameWithSource()
        }
    }

    private func syncFrameWithSource() {
        guard let live = WindowEnumerationService.shared.liveFrame(of: source) else { return }
        let appKit = appKitFrame(from: live)
        if !appKit.equalTo(frame) {
            setFrame(appKit, display: true)
        }
    }

    // MARK: - Capture

    private func startCapture() {
        Task { [weak self] in
            guard let self else { return }
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
                guard let scWindow = content.windows.first(where: { $0.windowID == self.source.id }) else { return }

                let filter = SCContentFilter(desktopIndependentWindow: scWindow)
                let configuration = SCStreamConfiguration()
                configuration.width = Int(self.source.frame.width * 2)
                configuration.height = Int(self.source.frame.height * 2)
                configuration.minimumFrameInterval = CMTime(value: 1, timescale: 30)
                configuration.pixelFormat = kCVPixelFormatType_32BGRA
                configuration.queueDepth = 5
                configuration.showsCursor = true

                let stream = SCStream(filter: filter, configuration: configuration, delegate: nil)
                let output = MirrorStreamOutput { [weak self] image in
                    guard let self else { return }
                    Task { @MainActor in
                        self.mirrorView.update(image: image)
                    }
                }
                try stream.addStreamOutput(output, type: .screen, sampleHandlerQueue: .main)
                try await stream.startCapture()
                await MainActor.run {
                    self.stream = stream
                    self.streamOutput = output
                    self.startTracking()
                }
            } catch {
                // Couldn't start capture — close window
                await MainActor.run { self.close() }
            }
        }
    }

    // MARK: - Move forwarding

    /// Apply a delta to the underlying window's position.
    func dragSourceWindow(by delta: CGSize) {
        guard let live = WindowEnumerationService.shared.liveFrame(of: source) else { return }
        let newOrigin = CGPoint(x: live.origin.x + delta.width, y: live.origin.y + delta.height)
        WindowEnumerationService.shared.move(source, to: newOrigin)
        // Mirror window follows on next tick
    }
}

// MARK: - Capture output

private final class MirrorStreamOutput: NSObject, SCStreamOutput, @unchecked Sendable {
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

// MARK: - Mirror view

final class AlwaysOnTopMirrorView: NSView {
    weak var mirrorPanel: AlwaysOnTopMirrorWindow?
    let source: WindowInfo

    private var image: CGImage?
    private let titleBarHeight: CGFloat = 22
    private var dragStartLocation: NSPoint?
    private var isDragging = false

    init(frame: NSRect, source: WindowInfo) {
        self.source = source
        super.init(frame: frame)
        wantsLayer = true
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
        // Background while waiting for first frame
        NSColor.black.withAlphaComponent(0.3).setFill()
        bounds.fill()

        if let image {
            ctx.saveGState()
            ctx.interpolationQuality = .high
            ctx.draw(image, in: bounds)
            ctx.restoreGState()
        }

        // Pinned border (accent color)
        NSColor.systemPink.withAlphaComponent(0.85).setStroke()
        let border = NSBezierPath(rect: bounds.insetBy(dx: 1, dy: 1))
        border.lineWidth = 2
        border.stroke()
    }

    // Title-bar drag region
    private var titleBarRect: NSRect {
        NSRect(x: 0, y: bounds.height - titleBarHeight, width: bounds.width, height: titleBarHeight)
    }

    override func mouseDown(with event: NSEvent) {
        let local = convert(event.locationInWindow, from: nil)
        if titleBarRect.contains(local) {
            dragStartLocation = NSEvent.mouseLocation
            isDragging = false
        } else {
            // Pass-through clicks to the underlying source window via raise
            WindowEnumerationService.shared.raise(source)
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard let start = dragStartLocation else { return }
        let current = NSEvent.mouseLocation
        let delta = CGSize(width: current.x - start.x, height: -(current.y - start.y))
        if !isDragging && hypot(delta.width, delta.height) < 4 { return }
        isDragging = true
        mirrorPanel?.dragSourceWindow(by: delta)
        dragStartLocation = current
    }

    override func mouseUp(with event: NSEvent) {
        if !isDragging, dragStartLocation != nil {
            // Click on title bar: just raise the source
            WindowEnumerationService.shared.raise(source)
        }
        dragStartLocation = nil
        isDragging = false
    }
}

// MARK: - Coordinate conversion

/// Converts a Quartz (top-left origin) frame to AppKit (bottom-left origin).
private func appKitFrame(from quartzFrame: CGRect) -> NSRect {
    let mainHeight = NSScreen.screens
        .map { $0.frame.maxY }
        .max() ?? (NSScreen.main?.frame.maxY ?? 0)
    return NSRect(
        x: quartzFrame.minX,
        y: mainHeight - quartzFrame.maxY,
        width: quartzFrame.width,
        height: quartzFrame.height
    )
}

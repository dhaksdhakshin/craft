import AppKit

// MARK: - ZoomIt Overlay Coordinator

@MainActor
final class ZoomItOverlay {
    var onCancel: (() -> Void)?

    private var zoomWindows: [ZoomItWindow] = []
    private var localKeyMonitor: Any?
    private var globalKeyMonitor: Any?
    private var isClosing = false

    /// Zoom configuration
    private let minZoom: CGFloat = 1.5
    private let maxZoom: CGFloat = 6.0
    private let zoomStep: CGFloat = 0.5
    private(set) var currentZoom: CGFloat = 1.5

    func show(initialMousePosition: NSPoint) {
        guard zoomWindows.isEmpty else { return }

        Task { [weak self] in
            guard let self else { return }
            await self.captureAndPresent(initialMousePosition: initialMousePosition)
        }
    }

    func zoomIn() {
        let next = min(maxZoom, currentZoom + zoomStep)
        if next == currentZoom { return }
        currentZoom = next
        zoomWindows.forEach { $0.setZoom(currentZoom) }
    }

    func zoomOut() {
        let next = currentZoom - zoomStep
        if next < minZoom {
            cancel()
            return
        }
        currentZoom = next
        zoomWindows.forEach { $0.setZoom(currentZoom) }
    }

    func cancel() {
        guard !isClosing else { return }
        cleanup()
        onCancel?()
    }

    // MARK: - Capture & present

    private func captureAndPresent(initialMousePosition: NSPoint) async {
        var snapshots: [(NSScreen, CGImage)] = []
        for screen in NSScreen.screens {
            do {
                let image = try await ScreenCaptureService.shared.captureFullDisplay(for: screen)
                snapshots.append((screen, image))
            } catch {
                continue
            }
        }

        await MainActor.run { [weak self] in
            guard let self else { return }
            for (screen, image) in snapshots {
                let window = ZoomItWindow(screen: screen, snapshot: image)
                window.setZoom(self.currentZoom)
                window.focusPoint = initialMousePosition
                window.orderFrontRegardless()
                self.zoomWindows.append(window)
            }
            self.installKeyMonitors()
            NSCursor.crosshair.push()
        }
    }

    // MARK: - Cleanup

    private func cleanup() {
        isClosing = true
        zoomWindows.forEach { $0.close() }
        zoomWindows.removeAll()
        if let localKeyMonitor { NSEvent.removeMonitor(localKeyMonitor) }
        if let globalKeyMonitor { NSEvent.removeMonitor(globalKeyMonitor) }
        localKeyMonitor = nil
        globalKeyMonitor = nil
        NSCursor.pop()
        currentZoom = minZoom
    }

    // MARK: - Escape key

    private func installKeyMonitors() {
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {
                self?.cancel()
                return nil
            }
            return event
        }
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {
                Task { @MainActor in self?.cancel() }
            }
        }
    }
}

// MARK: - ZoomIt Window (one per screen)

final class ZoomItWindow: NSPanel {
    private let zoomView: ZoomItView

    /// Drives the zoom view. Setting this updates the rendered zoom factor.
    func setZoom(_ zoom: CGFloat) {
        zoomView.zoom = zoom
    }

    /// Optional initial focus point in AppKit global coordinates.
    var focusPoint: NSPoint? {
        didSet {
            if let pt = focusPoint {
                zoomView.setInitialFocusPoint(pt)
            }
        }
    }

    init(screen: NSScreen, snapshot: CGImage) {
        zoomView = ZoomItView(frame: NSRect(origin: .zero, size: screen.frame.size), snapshot: snapshot, screen: screen)
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = true
        backgroundColor = .black
        level = .screenSaver
        sharingType = .none
        acceptsMouseMovedEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        contentView = zoomView
        setFrame(screen.frame, display: true)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    override func mouseMoved(with event: NSEvent) {
        zoomView.handleMouseMoved(globalPoint: NSEvent.mouseLocation)
    }
    override func mouseDown(with event: NSEvent) {
        zoomView.beginStroke(globalPoint: NSEvent.mouseLocation)
    }
    override func mouseDragged(with event: NSEvent) {
        zoomView.extendStroke(globalPoint: NSEvent.mouseLocation)
    }
    override func mouseUp(with event: NSEvent) {
        zoomView.endStroke()
    }
}

// MARK: - ZoomIt View

final class ZoomItView: NSView {
    private let snapshot: CGImage
    private let screenFrame: NSRect
    private let screenScale: CGFloat
    private let snapshotPixelSize: NSSize

    /// Zoom factor (1.5 → 6.0)
    var zoom: CGFloat = 2.0 {
        didSet {
            // Clamp focus so it doesn't jump out of bounds when zooming
            clampFocus()
            needsDisplay = true
        }
    }

    /// Focus point in AppKit global screen coordinates (the point under the cursor).
    private var focusPoint: NSPoint = .zero

    /// Annotation strokes drawn on the zoomed surface.
    /// Stored in local view coordinates for this screen.
    private var strokes: [[NSPoint]] = []
    private var currentStroke: [NSPoint] = []

    private let strokeColor = NSColor.systemRed
    private let strokeWidth: CGFloat = 4.0

    init(frame: NSRect, snapshot: CGImage, screen: NSScreen) {
        self.snapshot = snapshot
        self.screenFrame = screen.frame
        self.screenScale = screen.backingScaleFactor
        self.snapshotPixelSize = NSSize(width: snapshot.width, height: snapshot.height)
        super.init(frame: frame)
        wantsLayer = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func setInitialFocusPoint(_ globalPoint: NSPoint) {
        focusPoint = globalPoint
        clampFocus()
        needsDisplay = true
    }

    func handleMouseMoved(globalPoint: NSPoint) {
        // Update focus to follow the cursor so user can pan around the zoomed view.
        focusPoint = globalPoint
        clampFocus()
        needsDisplay = true
    }

    func beginStroke(globalPoint: NSPoint) {
        let local = localPoint(forGlobal: globalPoint)
        currentStroke = [local]
        needsDisplay = true
    }

    func extendStroke(globalPoint: NSPoint) {
        let local = localPoint(forGlobal: globalPoint)
        currentStroke.append(local)
        needsDisplay = true
    }

    func endStroke() {
        if currentStroke.count > 1 {
            strokes.append(currentStroke)
        }
        currentStroke.removeAll()
        needsDisplay = true
    }

    // MARK: - Drawing

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        // Compute the source rect (in snapshot pixel space) that, when scaled to bounds, gives us `zoom` magnification.
        let viewW = bounds.width
        let viewH = bounds.height
        let srcW = (viewW / zoom) * screenScale
        let srcH = (viewH / zoom) * screenScale

        // Convert focus point to snapshot pixel coordinates
        // AppKit y (bottom-up) → CGImage y (top-down)
        let focusLocal = NSPoint(
            x: focusPoint.x - screenFrame.minX,
            y: focusPoint.y - screenFrame.minY
        )
        let focusPxX = focusLocal.x * screenScale
        let focusPxY = (screenFrame.height - focusLocal.y) * screenScale

        var srcOriginX = focusPxX - srcW / 2
        var srcOriginY = focusPxY - srcH / 2
        srcOriginX = max(0, min(snapshotPixelSize.width - srcW, srcOriginX))
        srcOriginY = max(0, min(snapshotPixelSize.height - srcH, srcOriginY))
        let srcRect = CGRect(x: srcOriginX, y: srcOriginY, width: srcW, height: srcH)

        if let cropped = snapshot.cropping(to: srcRect) {
            ctx.saveGState()
            ctx.interpolationQuality = .medium
            ctx.draw(cropped, in: bounds)
            ctx.restoreGState()
        }

        // Draw strokes on top
        strokeColor.setStroke()
        for stroke in strokes {
            drawPath(stroke)
        }
        if !currentStroke.isEmpty {
            drawPath(currentStroke)
        }

        // Draw zoom indicator badge
        drawZoomBadge()
    }

    private func drawPath(_ points: [NSPoint]) {
        guard let first = points.first else { return }
        let path = NSBezierPath()
        path.move(to: first)
        for point in points.dropFirst() {
            path.line(to: point)
        }
        path.lineWidth = strokeWidth
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.stroke()
    }

    private func drawZoomBadge() {
        let text = String(format: "%.1f×", zoom)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 13, weight: .bold),
            .foregroundColor: NSColor.white
        ]
        let string = NSAttributedString(string: text, attributes: attrs)
        let size = string.size()
        let badgeRect = NSRect(
            x: bounds.maxX - size.width - 30,
            y: bounds.maxY - size.height - 30,
            width: size.width + 16,
            height: size.height + 8
        )
        NSColor.black.withAlphaComponent(0.7).setFill()
        NSBezierPath(roundedRect: badgeRect, xRadius: 6, yRadius: 6).fill()
        string.draw(at: NSPoint(x: badgeRect.minX + 8, y: badgeRect.minY + 4))
    }

    // MARK: - Coordinate helpers

    private func localPoint(forGlobal global: NSPoint) -> NSPoint {
        NSPoint(x: global.x - screenFrame.minX, y: global.y - screenFrame.minY)
    }

    private func clampFocus() {
        // Keep the focus point within the screen bounds so the source rect stays valid.
        focusPoint.x = max(screenFrame.minX, min(screenFrame.maxX, focusPoint.x))
        focusPoint.y = max(screenFrame.minY, min(screenFrame.maxY, focusPoint.y))
    }
}

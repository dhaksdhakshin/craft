import AppKit

// MARK: - Modes

enum ScreenRulerMode: String, CaseIterable, Identifiable {
    case bounds, cross, horizontal, vertical
    var id: String { rawValue }

    var iconName: String {
        switch self {
        case .bounds: "square.dashed"
        case .cross: "plus"
        case .horizontal: "minus"
        case .vertical: "minus"  // rotated 90° in setupUI
        }
    }
}

// MARK: - Overlay Coordinator

final class ScreenRulerOverlay {
    var onCancel: (() -> Void)?

    private var rulerWindows: [ScreenRulerWindow] = []
    private var toolbarWindow: ScreenRulerToolbarWindow?
    private var globalKeyMonitor: Any?
    private var localKeyMonitor: Any?
    private var globalMouseMonitor: Any?
    private var localMouseMonitor: Any?

    private var snapshots: [CGDirectDisplayID: SnapshotData] = [:]
    private var tolerance: Int = 18
    private var mode: ScreenRulerMode = .horizontal
    private var isClosing = false

    func show() {
        guard rulerWindows.isEmpty else { return }

        // Capture each screen first (snapshot mode), then show overlays
        Task { [weak self] in
            guard let self else { return }
            await self.captureSnapshots()
            await MainActor.run {
                self.presentWindows()
            }
        }
    }

    func cancel() {
        guard !isClosing else { return }
        cleanup()
        onCancel?()
    }

    // MARK: - Snapshot capture

    private func captureSnapshots() async {
        var collected: [CGDirectDisplayID: SnapshotData] = [:]
        for screen in NSScreen.screens {
            guard let displayID = screen.craftDisplayID else { continue }
            do {
                let image = try await ScreenCaptureService.shared.captureFullDisplay(for: screen)
                if let data = SnapshotData(image: image, screen: screen) {
                    collected[displayID] = data
                }
            } catch {
                continue
            }
        }
        await MainActor.run { self.snapshots = collected }
    }

    // MARK: - Window presentation

    @MainActor
    private func presentWindows() {
        for screen in NSScreen.screens {
            let window = ScreenRulerWindow(screen: screen)
            window.snapshot = screen.craftDisplayID.flatMap { snapshots[$0] }
            window.mode = mode
            window.tolerance = tolerance
            window.orderFrontRegardless()
            rulerWindows.append(window)
        }

        let toolbar = ScreenRulerToolbarWindow()
        toolbar.tolerance = tolerance
        toolbar.mode = mode
        toolbar.onModeChange = { [weak self] newMode in
            self?.mode = newMode
            self?.rulerWindows.forEach { $0.mode = newMode }
        }
        toolbar.onToleranceChange = { [weak self] newTolerance in
            self?.tolerance = newTolerance
            self?.rulerWindows.forEach { $0.tolerance = newTolerance }
        }
        toolbar.onClose = { [weak self] in
            self?.cancel()
        }
        toolbar.present()
        toolbarWindow = toolbar

        installMonitors()
    }

    // MARK: - Event monitoring

    private func installMonitors() {
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {
                Task { @MainActor in self?.cancel() }
            }
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 {
                self?.cancel()
                return nil
            }
            return event
        }
        globalMouseMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] _ in
            Task { @MainActor in self?.updateMousePosition() }
        }
        localMouseMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved, .leftMouseDragged]) { [weak self] event in
            self?.updateMousePosition()
            return event
        }
        updateMousePosition()
    }

    @MainActor
    private func updateMousePosition() {
        let location = NSEvent.mouseLocation
        for window in rulerWindows {
            window.updateMouseLocation(location)
        }
    }

    private func cleanup() {
        isClosing = true
        rulerWindows.forEach { $0.close() }
        rulerWindows.removeAll()
        toolbarWindow?.close()
        toolbarWindow = nil

        for monitor in [globalKeyMonitor, localKeyMonitor, globalMouseMonitor, localMouseMonitor] {
            if let monitor { NSEvent.removeMonitor(monitor) }
        }
        globalKeyMonitor = nil
        localKeyMonitor = nil
        globalMouseMonitor = nil
        localMouseMonitor = nil

        snapshots.removeAll()
    }
}

// MARK: - Snapshot data with edge detection

struct SnapshotData {
    let pixels: [UInt8]
    let bytesPerRow: Int
    let pixelWidth: Int
    let pixelHeight: Int
    let scale: CGFloat
    let screenFrame: CGRect

    init?(image: CGImage, screen: NSScreen) {
        let width = image.width
        let height = image.height
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let space = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue

        guard let context = pixels.withUnsafeMutableBytes({ raw -> CGContext? in
            CGContext(
                data: raw.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: bytesPerRow,
                space: space,
                bitmapInfo: bitmapInfo
            )
        }) else { return nil }

        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

        self.pixels = pixels
        self.bytesPerRow = bytesPerRow
        self.pixelWidth = width
        self.pixelHeight = height
        self.scale = screen.backingScaleFactor
        self.screenFrame = screen.frame
    }

    /// Brightness at pixel (in image coordinate space, top-left origin)
    private func brightness(x: Int, y: Int) -> Int {
        let i = y * bytesPerRow + x * 4
        let r = Int(pixels[i])
        let g = Int(pixels[i + 1])
        let b = Int(pixels[i + 2])
        return (r * 299 + g * 587 + b * 114) / 1000
    }

    /// Convert AppKit point to image-space pixel coords (top-left origin).
    private func imagePoint(forAppKit point: CGPoint) -> (x: Int, y: Int) {
        let lx = (point.x - screenFrame.minX) * scale
        let ly = (screenFrame.maxY - point.y) * scale
        return (Int(lx.rounded()), Int(ly.rounded()))
    }

    /// Convert image-space pixel x back to AppKit x.
    private func appKitX(fromImageX x: Int) -> CGFloat {
        screenFrame.minX + CGFloat(x) / scale
    }

    /// Convert image-space pixel y back to AppKit y.
    private func appKitY(fromImageY y: Int) -> CGFloat {
        screenFrame.maxY - CGFloat(y) / scale
    }

    /// Scan horizontally on a given image-y row from a starting x in the given direction.
    /// Returns the image-x at the first edge whose brightness delta exceeds tolerance.
    private func scanHorizontal(fromX startX: Int, y: Int, direction: Int, tolerance: Int) -> Int {
        guard y >= 1, y < pixelHeight - 1 else {
            return direction > 0 ? pixelWidth - 1 : 0
        }
        let baseline = brightness(x: startX, y: y)
        var x = startX + direction
        let limit = direction > 0 ? pixelWidth - 1 : 0
        while (direction > 0 ? x < limit : x > limit) {
            let current = brightness(x: x, y: y)
            if abs(current - baseline) > tolerance {
                return x
            }
            x += direction
        }
        return limit
    }

    private func scanVertical(fromY startY: Int, x: Int, direction: Int, tolerance: Int) -> Int {
        guard x >= 1, x < pixelWidth - 1 else {
            return direction > 0 ? pixelHeight - 1 : 0
        }
        let baseline = brightness(x: x, y: startY)
        var y = startY + direction
        let limit = direction > 0 ? pixelHeight - 1 : 0
        while (direction > 0 ? y < limit : y > limit) {
            let current = brightness(x: x, y: y)
            if abs(current - baseline) > tolerance {
                return y
            }
            y += direction
        }
        return limit
    }

    /// Returns the AppKit x range (left, right) of the edge segment at the given AppKit point.
    func horizontalEdges(at point: CGPoint, tolerance: Int) -> (left: CGFloat, right: CGFloat)? {
        let (px, py) = imagePoint(forAppKit: point)
        guard px >= 0, px < pixelWidth, py >= 0, py < pixelHeight else { return nil }
        let leftPx = scanHorizontal(fromX: px, y: py, direction: -1, tolerance: tolerance)
        let rightPx = scanHorizontal(fromX: px, y: py, direction: +1, tolerance: tolerance)
        return (appKitX(fromImageX: leftPx), appKitX(fromImageX: rightPx))
    }

    func verticalEdges(at point: CGPoint, tolerance: Int) -> (top: CGFloat, bottom: CGFloat)? {
        let (px, py) = imagePoint(forAppKit: point)
        guard px >= 0, px < pixelWidth, py >= 0, py < pixelHeight else { return nil }
        let topPx = scanVertical(fromY: py, x: px, direction: -1, tolerance: tolerance)
        let bottomPx = scanVertical(fromY: py, x: px, direction: +1, tolerance: tolerance)
        // top in image space (smaller y) maps to higher AppKit y
        return (appKitY(fromImageY: topPx), appKitY(fromImageY: bottomPx))
    }
}

// MARK: - Ruler Window (one per screen)

final class ScreenRulerWindow: NSPanel {
    var snapshot: SnapshotData? {
        didSet { (contentView as? ScreenRulerView)?.snapshot = snapshot; (contentView as? ScreenRulerView)?.needsDisplay = true }
    }
    var mode: ScreenRulerMode = .horizontal {
        didSet { (contentView as? ScreenRulerView)?.mode = mode; (contentView as? ScreenRulerView)?.needsDisplay = true }
    }
    var tolerance: Int = 18 {
        didSet { (contentView as? ScreenRulerView)?.tolerance = tolerance; (contentView as? ScreenRulerView)?.needsDisplay = true }
    }

    init(screen: NSScreen) {
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        level = .screenSaver
        sharingType = .none
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        let view = ScreenRulerView(frame: NSRect(origin: .zero, size: screen.frame.size))
        view.windowFrame = screen.frame
        contentView = view
        setFrame(screen.frame, display: true)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func updateMouseLocation(_ location: NSPoint) {
        guard let view = contentView as? ScreenRulerView else { return }
        view.mouseLocation = location
        view.needsDisplay = true
    }
}// MARK: - Ruler View

final class ScreenRulerView: NSView {
    var snapshot: SnapshotData?
    var mode: ScreenRulerMode = .horizontal
    var tolerance: Int = 18
    var mouseLocation: NSPoint = .zero
    var windowFrame: NSRect = .zero

    private let lineColor = NSColor.systemRed
    private let badgeBackground = NSColor.black.withAlphaComponent(0.78)

    override func draw(_ dirtyRect: NSRect) {
        guard windowFrame.contains(mouseLocation) else { return }

        let local = NSPoint(
            x: mouseLocation.x - windowFrame.minX,
            y: mouseLocation.y - windowFrame.minY
        )

        switch mode {
        case .horizontal:
            drawHorizontalRuler(at: local)
        case .vertical:
            drawVerticalRuler(at: local)
        case .cross:
            drawHorizontalRuler(at: local)
            drawVerticalRuler(at: local)
        case .bounds:
            drawBoundsRuler(at: local)
        }
    }

    // MARK: - Horizontal

    private func drawHorizontalRuler(at local: NSPoint) {
        guard let snapshot,
              let edges = snapshot.horizontalEdges(at: mouseLocation, tolerance: tolerance) else {
            return
        }
        let leftLocal = edges.left - windowFrame.minX
        let rightLocal = edges.right - windowFrame.minX
        let widthPx = Int(round(edges.right - edges.left))

        drawHorizontalLine(fromX: leftLocal, toX: rightLocal, y: local.y)
        drawCap(at: NSPoint(x: leftLocal, y: local.y), vertical: true)
        drawCap(at: NSPoint(x: rightLocal, y: local.y), vertical: true)
        drawBadge(text: "\(widthPx) px", at: NSPoint(x: local.x + 14, y: local.y + 14))
    }

    // MARK: - Vertical

    private func drawVerticalRuler(at local: NSPoint) {
        guard let snapshot,
              let edges = snapshot.verticalEdges(at: mouseLocation, tolerance: tolerance) else {
            return
        }
        let topLocal = edges.top - windowFrame.minY
        let bottomLocal = edges.bottom - windowFrame.minY
        let heightPx = Int(round(edges.top - edges.bottom))

        drawVerticalLine(fromY: bottomLocal, toY: topLocal, x: local.x)
        drawCap(at: NSPoint(x: local.x, y: topLocal), vertical: false)
        drawCap(at: NSPoint(x: local.x, y: bottomLocal), vertical: false)
        drawBadge(text: "\(heightPx) px", at: NSPoint(x: local.x + 14, y: local.y + 14))
    }

    // MARK: - Bounds

    private func drawBoundsRuler(at local: NSPoint) {
        guard let snapshot,
              let h = snapshot.horizontalEdges(at: mouseLocation, tolerance: tolerance),
              let v = snapshot.verticalEdges(at: mouseLocation, tolerance: tolerance) else {
            return
        }
        let leftLocal = h.left - windowFrame.minX
        let rightLocal = h.right - windowFrame.minX
        let topLocal = v.top - windowFrame.minY
        let bottomLocal = v.bottom - windowFrame.minY

        let rect = NSRect(
            x: leftLocal,
            y: bottomLocal,
            width: rightLocal - leftLocal,
            height: topLocal - bottomLocal
        )
        let widthPx = Int(round(rect.width))
        let heightPx = Int(round(rect.height))

        lineColor.setStroke()
        let path = NSBezierPath(rect: rect)
        path.lineWidth = 1.5
        path.stroke()

        drawBadge(text: "\(widthPx) × \(heightPx) px", at: NSPoint(x: rect.maxX + 8, y: rect.minY - 26))
    }

    // MARK: - Drawing helpers

    private func drawHorizontalLine(fromX x1: CGFloat, toX x2: CGFloat, y: CGFloat) {
        lineColor.setStroke()
        let path = NSBezierPath()
        path.move(to: NSPoint(x: x1, y: y))
        path.line(to: NSPoint(x: x2, y: y))
        path.lineWidth = 1.5
        path.stroke()
    }

    private func drawVerticalLine(fromY y1: CGFloat, toY y2: CGFloat, x: CGFloat) {
        lineColor.setStroke()
        let path = NSBezierPath()
        path.move(to: NSPoint(x: x, y: y1))
        path.line(to: NSPoint(x: x, y: y2))
        path.lineWidth = 1.5
        path.stroke()
    }

    /// Draws a small perpendicular cap (T-end) at the given point.
    private func drawCap(at point: NSPoint, vertical: Bool) {
        let length: CGFloat = 10
        lineColor.setStroke()
        let path = NSBezierPath()
        if vertical {
            path.move(to: NSPoint(x: point.x, y: point.y - length / 2))
            path.line(to: NSPoint(x: point.x, y: point.y + length / 2))
        } else {
            path.move(to: NSPoint(x: point.x - length / 2, y: point.y))
            path.line(to: NSPoint(x: point.x + length / 2, y: point.y))
        }
        path.lineWidth = 1.5
        path.stroke()
    }

    private func drawBadge(text: String, at point: NSPoint) {
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11, weight: .semibold),
            .foregroundColor: NSColor.white
        ]
        let string = NSAttributedString(string: text, attributes: attrs)
        let size = string.size()
        let padding: CGFloat = 6
        let badgeRect = NSRect(
            x: point.x,
            y: point.y,
            width: size.width + padding * 2,
            height: size.height + padding
        )

        badgeBackground.setFill()
        NSBezierPath(roundedRect: badgeRect, xRadius: 4, yRadius: 4).fill()
        string.draw(at: NSPoint(x: badgeRect.minX + padding, y: badgeRect.minY + padding / 2))
    }
}

// MARK: - Toolbar Window

final class ScreenRulerToolbarWindow: NSPanel {
    var tolerance: Int = 18
    var mode: ScreenRulerMode = .horizontal
    var onModeChange: ((ScreenRulerMode) -> Void)?
    var onToleranceChange: ((Int) -> Void)?
    var onClose: (() -> Void)?

    private var toolbarView: ScreenRulerToolbarView!

    init() {
        let size = NSSize(width: 380, height: 56)
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        level = .screenSaver + 2
        sharingType = .none
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        hasShadow = true

        toolbarView = ScreenRulerToolbarView(frame: NSRect(origin: .zero, size: size))
        toolbarView.tolerance = tolerance
        toolbarView.mode = mode
        toolbarView.onModeChange = { [weak self] newMode in
            self?.mode = newMode
            self?.toolbarView.mode = newMode
            self?.onModeChange?(newMode)
        }
        toolbarView.onToleranceChange = { [weak self] newTolerance in
            self?.tolerance = newTolerance
            self?.onToleranceChange?(newTolerance)
        }
        toolbarView.onClose = { [weak self] in self?.onClose?() }
        contentView = toolbarView
    }

    func present() {
        if let screen = NSScreen.main {
            let frame = self.frame
            let origin = NSPoint(
                x: screen.frame.midX - frame.width / 2,
                y: screen.frame.maxY - frame.height - 80
            )
            setFrameOrigin(origin)
        }
        orderFrontRegardless()
    }
}

// MARK: - Toolbar View

final class ScreenRulerToolbarView: NSView {
    var tolerance: Int = 18 {
        didSet { needsDisplay = true; updateLabels() }
    }
    var mode: ScreenRulerMode = .horizontal {
        didSet { updateButtonStates() }
    }
    var onModeChange: ((ScreenRulerMode) -> Void)?
    var onToleranceChange: ((Int) -> Void)?
    var onClose: (() -> Void)?

    private let toleranceLabel = NSTextField(labelWithString: "")
    private let snapshotLabel = NSTextField(labelWithString: "Snapshot")
    private var modeButtons: [(ScreenRulerMode, NSButton)] = []
    private let closeButton = NSButton()
    private var trackingArea: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        setupUI()
        updateLabels()
        updateButtonStates()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        // Glass-like rounded background
        let path = NSBezierPath(roundedRect: bounds, xRadius: 14, yRadius: 14)
        NSColor(white: 0.12, alpha: 0.92).setFill()
        path.fill()
        NSColor.white.withAlphaComponent(0.08).setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    private func setupUI() {
        // Tolerance label (left)
        toleranceLabel.font = .systemFont(ofSize: 11, weight: .medium)
        toleranceLabel.textColor = NSColor.white.withAlphaComponent(0.85)
        toleranceLabel.frame = NSRect(x: 16, y: 30, width: 120, height: 14)
        toleranceLabel.isEditable = false
        toleranceLabel.isBordered = false
        toleranceLabel.drawsBackground = false
        addSubview(toleranceLabel)

        // Snapshot indicator
        snapshotLabel.font = .systemFont(ofSize: 11, weight: .medium)
        snapshotLabel.textColor = NSColor.white.withAlphaComponent(0.6)
        snapshotLabel.frame = NSRect(x: 16, y: 12, width: 120, height: 14)
        snapshotLabel.isEditable = false
        snapshotLabel.isBordered = false
        snapshotLabel.drawsBackground = false
        addSubview(snapshotLabel)

        // Mode buttons
        let modeContainer = NSView(frame: NSRect(x: 152, y: 12, width: 178, height: 32))
        modeContainer.wantsLayer = true
        modeContainer.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.08).cgColor
        modeContainer.layer?.cornerRadius = 8
        addSubview(modeContainer)

        let buttonWidth: CGFloat = 40
        for (i, m) in ScreenRulerMode.allCases.enumerated() {
            let button = NSButton()
            button.bezelStyle = .inline
            button.isBordered = false
            button.title = ""
            let symbolConfig = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
            if m == .vertical {
                // Custom-drawn vertical line for clean rendering
                button.image = Self.verticalLineImage()
            } else {
                button.image = NSImage(systemSymbolName: m.iconName, accessibilityDescription: m.rawValue)?
                    .withSymbolConfiguration(symbolConfig)
            }
            button.contentTintColor = .white
            button.frame = NSRect(x: CGFloat(i) * buttonWidth + 4, y: 4, width: buttonWidth - 4, height: 24)
            button.target = self
            button.action = #selector(modeButtonClicked(_:))
            button.tag = i
            button.wantsLayer = true
            button.layer?.cornerRadius = 6
            modeContainer.addSubview(button)
            modeButtons.append((m, button))
        }

        // Close button
        closeButton.bezelStyle = .inline
        closeButton.isBordered = false
        closeButton.title = ""
        closeButton.image = NSImage(systemSymbolName: "xmark", accessibilityDescription: "Close")
        closeButton.contentTintColor = NSColor.white.withAlphaComponent(0.7)
        closeButton.frame = NSRect(x: 340, y: 16, width: 24, height: 24)
        closeButton.target = self
        closeButton.action = #selector(closeClicked)
        addSubview(closeButton)
    }

    /// Draws a clean centered vertical line as a template image, matching the weight of `minus`.
    private static func verticalLineImage() -> NSImage {
        let size = NSSize(width: 16, height: 16)
        let image = NSImage(size: size, flipped: false) { rect in
            NSColor.black.setFill()
            let lineWidth: CGFloat = 2
            let lineHeight: CGFloat = 12
            let lineRect = NSRect(
                x: (rect.width - lineWidth) / 2,
                y: (rect.height - lineHeight) / 2,
                width: lineWidth,
                height: lineHeight
            )
            NSBezierPath(roundedRect: lineRect, xRadius: lineWidth / 2, yRadius: lineWidth / 2).fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    private func updateLabels() {
        toleranceLabel.stringValue = "Tolerance \(tolerance) ●"
    }

    private func updateButtonStates() {
        for (m, button) in modeButtons {
            if m == mode {
                button.layer?.backgroundColor = NSColor.systemBlue.cgColor
                button.contentTintColor = .white
            } else {
                button.layer?.backgroundColor = NSColor.clear.cgColor
                button.contentTintColor = NSColor.white.withAlphaComponent(0.65)
            }
        }
    }

    @objc private func modeButtonClicked(_ sender: NSButton) {
        let m = ScreenRulerMode.allCases[sender.tag]
        mode = m
        onModeChange?(m)
    }

    @objc private func closeClicked() {
        onClose?()
    }

    override func scrollWheel(with event: NSEvent) {
        let delta = event.scrollingDeltaY
        if abs(delta) > 0.1 {
            let newTolerance = max(2, min(80, tolerance + (delta > 0 ? 1 : -1)))
            if newTolerance != tolerance {
                tolerance = newTolerance
                onToleranceChange?(tolerance)
            }
        }
    }
}

// MARK: - NSImage rotation helper

private extension NSImage {
    func rotated(byDegrees degrees: CGFloat) -> NSImage {
        let radians = degrees * .pi / 180
        let newImage = NSImage(size: size, flipped: false) { rect in
            let transform = NSAffineTransform()
            transform.translateX(by: rect.width / 2, yBy: rect.height / 2)
            transform.rotate(byRadians: radians)
            transform.translateX(by: -rect.width / 2, yBy: -rect.height / 2)
            transform.concat()
            self.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1.0)
            return true
        }
        newImage.isTemplate = self.isTemplate
        return newImage
    }
}

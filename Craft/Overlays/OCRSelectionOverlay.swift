import AppKit

final class OCRSelectionOverlay {
    var onRegionSelected: ((CGRect) -> Void)?
    var onCancel: (() -> Void)?

    private var windows: [OCRSelectionOverlayWindow] = []
    private var globalKeyMonitor: Any?
    private var localKeyMonitor: Any?
    private var startPoint: NSPoint?
    private var selectionRect = CGRect.zero
    private var cursorPushed = false
    private var isClosing = false

    func show() {
        guard windows.isEmpty else { return }

        for screen in NSScreen.screens {
            let window = OCRSelectionOverlayWindow(screen: screen)
            window.onMouseDown = { [weak self] point in self?.begin(at: point) }
            window.onMouseDragged = { [weak self] point in self?.drag(to: point) }
            window.onMouseUp = { [weak self] point in self?.finish(at: point) }
            window.onCancel = { [weak self] in self?.cancel() }
            window.orderFrontRegardless()
            windows.append(window)
        }

        NSCursor.crosshair.push()
        cursorPushed = true
        installEscapeMonitors()
    }

    func cancel() {
        guard !isClosing else { return }
        cleanup()
        onCancel?()
    }

    private func begin(at point: NSPoint) {
        startPoint = point
        selectionRect = .zero
        updateWindows()
    }

    private func drag(to point: NSPoint) {
        guard let startPoint else { return }
        selectionRect = CGRect(
            x: min(startPoint.x, point.x),
            y: min(startPoint.y, point.y),
            width: abs(point.x - startPoint.x),
            height: abs(point.y - startPoint.y)
        )
        updateWindows()
    }

    private func finish(at point: NSPoint) {
        drag(to: point)
        let selected = selectionRect.integral
        guard selected.width >= 8, selected.height >= 8 else {
            cancel()
            return
        }
        cleanup()
        onRegionSelected?(selected)
    }

    private func updateWindows() {
        for window in windows {
            window.update(selectionRect: selectionRect)
        }
    }

    private func cleanup() {
        isClosing = true
        windows.forEach { $0.close() }
        windows.removeAll()
        if cursorPushed {
            NSCursor.pop()
            cursorPushed = false
        }
        if let globalKeyMonitor {
            NSEvent.removeMonitor(globalKeyMonitor)
            self.globalKeyMonitor = nil
        }
        if let localKeyMonitor {
            NSEvent.removeMonitor(localKeyMonitor)
            self.localKeyMonitor = nil
        }
        startPoint = nil
        selectionRect = .zero
    }

    private func installEscapeMonitors() {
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
    }
}

private final class OCRSelectionOverlayWindow: NSPanel {
    var onMouseDown: ((NSPoint) -> Void)?
    var onMouseDragged: ((NSPoint) -> Void)?
    var onMouseUp: ((NSPoint) -> Void)?
    var onCancel: (() -> Void)?

    private let overlayView: OCRSelectionOverlayView

    init(screen: NSScreen) {
        overlayView = OCRSelectionOverlayView(frame: NSRect(origin: .zero, size: screen.frame.size))
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        level = .screenSaver
        acceptsMouseMovedEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        contentView = overlayView
        setFrame(screen.frame, display: true)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func update(selectionRect: CGRect) {
        overlayView.selectionRect = selectionRect
        overlayView.needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        onMouseDown?(NSEvent.mouseLocation)
    }

    override func mouseDragged(with event: NSEvent) {
        onMouseDragged?(NSEvent.mouseLocation)
    }

    override func mouseUp(with event: NSEvent) {
        onMouseUp?(NSEvent.mouseLocation)
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            onCancel?()
        } else {
            super.keyDown(with: event)
        }
    }
}

private final class OCRSelectionOverlayView: NSView {
    var selectionRect = CGRect.zero

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.48).setFill()
        bounds.fill()

        drawInstruction()
        guard !selectionRect.isEmpty, let windowFrame = window?.frame else { return }

        let localRect = CGRect(
            x: selectionRect.minX - windowFrame.minX,
            y: selectionRect.minY - windowFrame.minY,
            width: selectionRect.width,
            height: selectionRect.height
        )
        guard bounds.intersects(localRect) else { return }

        NSGraphicsContext.current?.cgContext.clear(localRect)
        NSColor.systemBlue.setStroke()
        let border = NSBezierPath(rect: localRect)
        border.lineWidth = 2
        border.stroke()

        NSColor.systemBlue.setFill()
        for point in [
            CGPoint(x: localRect.minX, y: localRect.minY),
            CGPoint(x: localRect.maxX, y: localRect.minY),
            CGPoint(x: localRect.minX, y: localRect.maxY),
            CGPoint(x: localRect.maxX, y: localRect.maxY)
        ] {
            NSBezierPath(ovalIn: CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)).fill()
        }

        if localRect.width > 56, localRect.height > 28 {
            drawDimensions(for: localRect)
        }
    }

    private func drawInstruction() {
        let string = NSAttributedString(
            string: "Drag to select text  •  Esc to cancel",
            attributes: [
                .font: NSFont.systemFont(ofSize: 13, weight: .medium),
                .foregroundColor: NSColor.white
            ]
        )
        let size = string.size()
        let rect = NSRect(
            x: bounds.midX - size.width / 2 - 16,
            y: bounds.maxY - size.height - 48,
            width: size.width + 32,
            height: size.height + 16
        )
        NSColor.black.withAlphaComponent(0.62).setFill()
        NSBezierPath(roundedRect: rect, xRadius: 8, yRadius: 8).fill()
        string.draw(at: NSPoint(x: rect.minX + 16, y: rect.minY + 8))
    }

    private func drawDimensions(for rect: CGRect) {
        let string = NSAttributedString(
            string: "\(Int(selectionRect.width)) x \(Int(selectionRect.height))",
            attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .medium),
                .foregroundColor: NSColor.white
            ]
        )
        let size = string.size()
        let bubble = NSRect(x: rect.minX + 8, y: rect.maxY - size.height - 14, width: size.width + 12, height: size.height + 6)
        NSColor.systemBlue.withAlphaComponent(0.95).setFill()
        NSBezierPath(roundedRect: bubble, xRadius: 4, yRadius: 4).fill()
        string.draw(at: NSPoint(x: bubble.minX + 6, y: bubble.minY + 3))
    }
}

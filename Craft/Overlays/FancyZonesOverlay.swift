import AppKit

/// Manages the zone overlay windows that appear during window dragging.
@MainActor
final class FancyZonesOverlay {
    static let shared = FancyZonesOverlay()

    private var overlayWindows: [FancyZonesOverlayWindow] = []
    private var dragMonitor: Any?
    private var mouseUpMonitor: Any?
    private var isShowing = false

    private init() {}

    var isEnabled: Bool = false

    /// Call when a window drag starts.
    func showOverlay() {
        guard isEnabled, !isShowing else { return }
        guard let layout = FancyZonesService.shared.activeLayout else { return }
        isShowing = true

        for screen in NSScreen.screens {
            let window = FancyZonesOverlayWindow(screen: screen, layout: layout)
            window.orderFrontRegardless()
            overlayWindows.append(window)
        }

        // Track mouse to highlight zones
        dragMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDragged]) { [weak self] _ in
            self?.updateHighlight()
        }
        mouseUpMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseUp]) { [weak self] _ in
            self?.handleDrop()
        }
    }

    func hideOverlay() {
        overlayWindows.forEach { $0.close() }
        overlayWindows.removeAll()
        if let m = dragMonitor { NSEvent.removeMonitor(m); dragMonitor = nil }
        if let m = mouseUpMonitor { NSEvent.removeMonitor(m); mouseUpMonitor = nil }
        isShowing = false
    }

    private func updateHighlight() {
        let mouseLocation = NSEvent.mouseLocation
        for window in overlayWindows {
            window.highlightZoneAt(mouseLocation)
        }
    }

    private func handleDrop() {
        let mouseLocation = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouseLocation) }),
              let zone = FancyZonesService.shared.zoneAt(point: mouseLocation, on: screen) else {
            hideOverlay()
            return
        }

        // Find the frontmost window (the one being dragged)
        // Small delay to let the window settle after drop
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            let windows = WindowEnumerationService.shared.listWindows()
            // The dragged window is likely the frontmost one near the mouse
            if let target = windows.first(where: { win in
                let winCenter = CGPoint(x: win.frame.midX, y: win.frame.midY)
                let distance = hypot(winCenter.x - mouseLocation.x, winCenter.y - (NSScreen.main?.frame.height ?? 0) + mouseLocation.y)
                return distance < 400
            }) ?? windows.first {
                FancyZonesService.shared.snap(window: target, to: zone, on: screen)
            }
            self?.hideOverlay()
        }
    }
}

// MARK: - Overlay Window

final class FancyZonesOverlayWindow: NSPanel {
    private let overlayView: FancyZonesOverlayView

    init(screen: NSScreen, layout: ZoneLayout) {
        overlayView = FancyZonesOverlayView(
            frame: NSRect(origin: .zero, size: screen.frame.size),
            layout: layout,
            screen: screen
        )
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        level = .floating
        sharingType = .none
        ignoresMouseEvents = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        contentView = overlayView
        setFrame(screen.frame, display: true)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func highlightZoneAt(_ globalPoint: NSPoint) {
        overlayView.highlightedZone = FancyZonesService.shared.zoneAt(
            point: globalPoint,
            on: overlayView.screen
        )
        overlayView.needsDisplay = true
    }
}

// MARK: - Overlay View

private final class FancyZonesOverlayView: NSView {
    let layout: ZoneLayout
    let screen: NSScreen
    var highlightedZone: Zone?

    init(frame: NSRect, layout: ZoneLayout, screen: NSScreen) {
        self.layout = layout
        self.screen = screen
        super.init(frame: frame)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func draw(_ dirtyRect: NSRect) {
        // Semi-transparent background
        NSColor.black.withAlphaComponent(0.15).setFill()
        bounds.fill()

        let service = FancyZonesService.shared

        for zone in layout.zones {
            let rect = service.appKitRect(for: zone, on: screen)
            // Convert to local coordinates
            let localRect = NSRect(
                x: rect.minX - (window?.frame.minX ?? 0),
                y: rect.minY - (window?.frame.minY ?? 0),
                width: rect.width,
                height: rect.height
            )

            let isHighlighted = zone.id == highlightedZone?.id

            // Zone background
            let bgColor = isHighlighted
                ? NSColor.systemBlue.withAlphaComponent(0.35)
                : NSColor.systemBlue.withAlphaComponent(0.08)
            bgColor.setFill()
            let bgPath = NSBezierPath(roundedRect: localRect, xRadius: 10, yRadius: 10)
            bgPath.fill()

            // Zone border
            let borderColor = isHighlighted
                ? NSColor.systemBlue.withAlphaComponent(0.9)
                : NSColor.systemBlue.withAlphaComponent(0.4)
            borderColor.setStroke()
            let borderPath = NSBezierPath(roundedRect: localRect.insetBy(dx: 1, dy: 1), xRadius: 9, yRadius: 9)
            borderPath.lineWidth = isHighlighted ? 3 : 1.5
            borderPath.setLineDash([6, 4], count: 2, phase: 0)
            borderPath.stroke()

            // Zone number
            if service.showNumbers {
                let text = zone.name.isEmpty ? "\(layout.zones.firstIndex(of: zone)! + 1)" : zone.name
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: NSFont.systemFont(ofSize: isHighlighted ? 32 : 24, weight: .bold),
                    .foregroundColor: isHighlighted
                        ? NSColor.white.withAlphaComponent(0.9)
                        : NSColor.systemBlue.withAlphaComponent(0.5)
                ]
                let str = NSAttributedString(string: text, attributes: attrs)
                let size = str.size()
                str.draw(at: NSPoint(
                    x: localRect.midX - size.width / 2,
                    y: localRect.midY - size.height / 2
                ))
            }
        }
    }
}

import AppKit

/// Monitors for window title-bar drags globally and triggers the FancyZones overlay.
@MainActor
final class FancyZonesDragMonitor {
    static let shared = FancyZonesDragMonitor()

    private var leftDownMonitor: Any?
    private var leftDragMonitor: Any?
    private var leftUpMonitor: Any?
    private var isDragging = false
    private var dragStartLocation: NSPoint?

    var isEnabled: Bool = false {
        didSet {
            if isEnabled { install() } else { uninstall() }
        }
    }

    private init() {}

    private func install() {
        uninstall()
        leftDownMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            self?.dragStartLocation = NSEvent.mouseLocation
            self?.isDragging = false
        }
        leftDragMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseDragged) { [weak self] _ in
            guard let self, let start = self.dragStartLocation else { return }
            let current = NSEvent.mouseLocation
            let distance = hypot(current.x - start.x, current.y - start.y)
            if !self.isDragging && distance > 12 {
                self.isDragging = true
                Task { @MainActor in
                    FancyZonesOverlay.shared.showOverlay()
                }
            }
        }
        leftUpMonitor = NSEvent.addGlobalMonitorForEvents(matching: .leftMouseUp) { [weak self] _ in
            self?.isDragging = false
            self?.dragStartLocation = nil
        }
    }

    private func uninstall() {
        if let m = leftDownMonitor { NSEvent.removeMonitor(m); leftDownMonitor = nil }
        if let m = leftDragMonitor { NSEvent.removeMonitor(m); leftDragMonitor = nil }
        if let m = leftUpMonitor { NSEvent.removeMonitor(m); leftUpMonitor = nil }
        isDragging = false
        FancyZonesOverlay.shared.hideOverlay()
    }
}

import AppKit
import ApplicationServices
import CoreGraphics

/// A snapshot of a window discovered on screen.
struct WindowInfo: Identifiable, Hashable {
    let id: CGWindowID
    let title: String
    let appName: String
    let appBundleID: String?
    let pid: pid_t
    let frame: CGRect
    let icon: NSImage?

    var displayTitle: String {
        title.isEmpty ? appName : title
    }
}

/// Lists open windows and exposes Accessibility helpers used by Always On Top.
final class WindowEnumerationService {
    static let shared = WindowEnumerationService()

    private init() {}

    /// Returns visible on-screen windows that look like real app windows,
    /// excluding the desktop, dock, menu bar, the picker itself, and any of
    /// Craft's own windows.
    func listWindows() -> [WindowInfo] {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let raw = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        let ownPID = pid_t(ProcessInfo.processInfo.processIdentifier)
        let runningApps = NSWorkspace.shared.runningApplications
        var seenIDs = Set<CGWindowID>()
        var results: [WindowInfo] = []

        for entry in raw {
            guard
                let windowID = entry[kCGWindowNumber as String] as? CGWindowID,
                let layer = entry[kCGWindowLayer as String] as? Int,
                layer == 0,                                      // normal app windows
                let pid = entry[kCGWindowOwnerPID as String] as? pid_t,
                pid != ownPID,                                   // skip our own windows
                let bounds = entry[kCGWindowBounds as String] as? [String: CGFloat],
                let x = bounds["X"], let y = bounds["Y"],
                let w = bounds["Width"], let h = bounds["Height"],
                w >= 80, h >= 60                                 // ignore tiny utility windows
            else { continue }

            // Deduplicate
            if !seenIDs.insert(windowID).inserted { continue }

            let title = (entry[kCGWindowName as String] as? String) ?? ""
            let app = runningApps.first { $0.processIdentifier == pid }
            let appName = (entry[kCGWindowOwnerName as String] as? String) ?? app?.localizedName ?? "Unknown"
            let bundleID = app?.bundleIdentifier
            let icon = app?.icon

            results.append(
                WindowInfo(
                    id: windowID,
                    title: title,
                    appName: appName,
                    appBundleID: bundleID,
                    pid: pid,
                    frame: CGRect(x: x, y: y, width: w, height: h),
                    icon: icon
                )
            )
        }

        // Stable order: by app name then title
        return results.sorted {
            if $0.appName == $1.appName { return $0.displayTitle < $1.displayTitle }
            return $0.appName < $1.appName
        }
    }

    // MARK: - Accessibility

    /// Returns the AX element for the given window, if accessible.
    func axWindow(for window: WindowInfo) -> AXUIElement? {
        let appElement = AXUIElementCreateApplication(window.pid)
        var value: AnyObject?
        guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &value) == .success,
              let windows = value as? [AXUIElement] else { return nil }

        // Match by frame because AX doesn't expose CGWindowID directly
        let target = window.frame
        var best: (AXUIElement, CGFloat)?
        for axWindow in windows {
            guard let frame = axWindowFrame(axWindow) else { continue }
            // score by how close the frames are (top-left distance + size delta)
            let dx = abs(frame.minX - target.minX)
            let dy = abs(frame.minY - target.minY)
            let dw = abs(frame.width - target.width)
            let dh = abs(frame.height - target.height)
            let score = dx + dy + dw + dh
            if best == nil || score < best!.1 {
                best = (axWindow, score)
            }
        }
        return best?.0
    }

    /// Raises a window so it appears above its app's other windows.
    @discardableResult
    func raise(_ window: WindowInfo) -> Bool {
        guard let element = axWindow(for: window) else { return false }
        return AXUIElementPerformAction(element, kAXRaiseAction as CFString) == .success
    }

    /// Move a window to a new top-left point in screen (Quartz / top-down) coordinates.
    @discardableResult
    func move(_ window: WindowInfo, to topLeft: CGPoint) -> Bool {
        guard let element = axWindow(for: window) else { return false }
        var point = topLeft
        guard let value = AXValueCreate(.cgPoint, &point) else { return false }
        return AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, value) == .success
    }

    /// Sets both position and size of a window via Accessibility.
    @discardableResult
    func setFrame(_ window: WindowInfo, to frame: CGRect) -> Bool {
        guard let element = axWindow(for: window) else { return false }
        var origin = frame.origin
        var size = frame.size
        var ok = true
        if let posValue = AXValueCreate(.cgPoint, &origin) {
            ok = ok && (AXUIElementSetAttributeValue(element, kAXPositionAttribute as CFString, posValue) == .success)
        }
        if let sizeValue = AXValueCreate(.cgSize, &size) {
            ok = ok && (AXUIElementSetAttributeValue(element, kAXSizeAttribute as CFString, sizeValue) == .success)
        }
        return ok
    }

    /// Returns the current frame of a window via Accessibility.
    func liveFrame(of window: WindowInfo) -> CGRect? {
        guard let element = axWindow(for: window) else { return nil }
        return axWindowFrame(element)
    }

    // MARK: - Internal

    private func axWindowFrame(_ element: AXUIElement) -> CGRect? {
        var posValue: AnyObject?
        var sizeValue: AnyObject?
        guard AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posValue) == .success,
              AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeValue) == .success
        else { return nil }
        guard let posObject = posValue,
              let sizeObject = sizeValue,
              CFGetTypeID(posObject) == AXValueGetTypeID(),
              CFGetTypeID(sizeObject) == AXValueGetTypeID() else { return nil }

        let positionAXValue = posObject as! AXValue
        let sizeAXValue = sizeObject as! AXValue
        guard AXValueGetType(positionAXValue) == .cgPoint,
              AXValueGetType(sizeAXValue) == .cgSize else { return nil }

        var origin = CGPoint.zero
        var size = CGSize.zero
        guard AXValueGetValue(positionAXValue, .cgPoint, &origin),
              AXValueGetValue(sizeAXValue, .cgSize, &size) else { return nil }
        return CGRect(origin: origin, size: size)
    }
}

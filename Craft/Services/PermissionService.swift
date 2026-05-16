import AppKit
import ApplicationServices
import Combine
import CoreGraphics

enum CraftPermission: CaseIterable, Identifiable {
    case screenRecording
    case accessibility

    var id: String { title }

    var title: String {
        switch self {
        case .screenRecording: "Screen Recording"
        case .accessibility: "Accessibility"
        }
    }

    var message: String {
        switch self {
        case .screenRecording:
            "Required to sample colors and OCR content from other apps, windows, images, PDFs, and video frames."
        case .accessibility:
            "Required so Craft can list windows from other apps and keep them on top."
        }
    }

    var settingsURL: URL {
        switch self {
        case .screenRecording:
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture")!
        case .accessibility:
            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
        }
    }
}

final class PermissionService: ObservableObject {
    static let shared = PermissionService()

    @Published private(set) var hasScreenRecording = CGPreflightScreenCaptureAccess()
    @Published private(set) var hasAccessibility = AXIsProcessTrusted()

    private init() {}

    var missingGlobalToolPermissions: [CraftPermission] {
        CraftPermission.allCases.filter { !hasPermission($0) }
    }

    func refresh() {
        hasScreenRecording = CGPreflightScreenCaptureAccess()
        hasAccessibility = AXIsProcessTrusted()
    }

    func hasPermission(_ permission: CraftPermission) -> Bool {
        switch permission {
        case .screenRecording: hasScreenRecording
        case .accessibility: hasAccessibility
        }
    }

    @discardableResult
    func requestScreenRecordingPrompt() -> Bool {
        let granted = CGRequestScreenCaptureAccess()
        refresh()
        return granted
    }

    @discardableResult
    func requestAccessibilityPrompt() -> Bool {
        let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true]
        let trusted = AXIsProcessTrustedWithOptions(opts as CFDictionary)
        refresh()
        return trusted
    }

    func openSettings(for permission: CraftPermission) {
        NSWorkspace.shared.open(permission.settingsURL)
    }
}

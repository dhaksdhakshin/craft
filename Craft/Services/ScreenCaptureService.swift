import AppKit
import CoreVideo
import ScreenCaptureKit

enum ScreenCaptureError: LocalizedError {
    case missingPermission
    case noDisplayForPoint
    case noDisplayForRect
    case captureFailed
    case cropFailed
    case unreadablePixel

    var errorDescription: String? {
        switch self {
        case .missingPermission: "Screen Recording permission is required."
        case .noDisplayForPoint: "No display contains the selected point."
        case .noDisplayForRect: "No display contains the selected region."
        case .captureFailed: "Unable to capture the screen."
        case .cropFailed: "Unable to crop the selected screen region."
        case .unreadablePixel: "Unable to read the selected pixel."
        }
    }
}

final class ScreenCaptureService {
    static let shared = ScreenCaptureService()

    private init() {}

    func color(at appKitPoint: CGPoint) async throws -> NSColor {
        guard PermissionService.shared.hasScreenRecording else {
            throw ScreenCaptureError.missingPermission
        }
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(appKitPoint) }) else {
            throw ScreenCaptureError.noDisplayForPoint
        }
        let image = try await captureDisplay(for: screen)
        guard let point = pixelPoint(for: appKitPoint, in: screen),
              let color = pixelColor(in: image, at: point) else {
            throw ScreenCaptureError.unreadablePixel
        }
        return color
    }

    func capture(region appKitRect: CGRect) async throws -> CGImage {
        guard PermissionService.shared.hasScreenRecording else {
            throw ScreenCaptureError.missingPermission
        }
        guard let screen = NSScreen.screens.first(where: { $0.frame.intersects(appKitRect) }) else {
            throw ScreenCaptureError.noDisplayForRect
        }

        let image = try await captureDisplay(for: screen)
        let clipped = appKitRect.intersection(screen.frame)
        let scale = screen.backingScaleFactor
        let cropRect = CGRect(
            x: (clipped.minX - screen.frame.minX) * scale,
            y: (screen.frame.maxY - clipped.maxY) * scale,
            width: clipped.width * scale,
            height: clipped.height * scale
        ).integral

        guard let cropped = image.cropping(to: cropRect) else {
            throw ScreenCaptureError.cropFailed
        }
        return cropped
    }

    func captureMagnifierArea(around appKitPoint: CGPoint, size: CGFloat) async -> CGImage? {
        guard PermissionService.shared.hasScreenRecording,
              let screen = NSScreen.screens.first(where: { $0.frame.contains(appKitPoint) }),
              let image = try? await captureDisplay(for: screen) else {
            return nil
        }
        let scale = screen.backingScaleFactor
        let cropRect = CGRect(
            x: (appKitPoint.x - screen.frame.minX - size / 2) * scale,
            y: (screen.frame.maxY - appKitPoint.y - size / 2) * scale,
            width: size * scale,
            height: size * scale
        ).integral
        return image.cropping(to: cropRect)
    }

    /// Captures the full display for the given screen at native resolution.
    /// Used by Screen Ruler for offline edge detection.
    func captureFullDisplay(for screen: NSScreen) async throws -> CGImage {
        guard PermissionService.shared.hasScreenRecording else {
            throw ScreenCaptureError.missingPermission
        }
        return try await captureDisplay(for: screen)
    }

    private func captureDisplay(for screen: NSScreen) async throws -> CGImage {
        guard let displayID = screen.displayID else {
            throw ScreenCaptureError.captureFailed
        }

        let content = try await shareableContent()
        guard let display = content.displays.first(where: { $0.displayID == displayID }) ?? content.displays.first else {
            throw ScreenCaptureError.captureFailed
        }

        let scale = Int(screen.backingScaleFactor)
        let filter = SCContentFilter(display: display, excludingWindows: [])
        let configuration = SCStreamConfiguration()
        // Use pixel dimensions so crop rects (which multiply by scale) align correctly
        configuration.width = display.width * scale
        configuration.height = display.height * scale
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.showsCursor = false

        return try await captureImage(filter: filter, configuration: configuration)
    }

    private func shareableContent() async throws -> SCShareableContent {
        try await withCheckedThrowingContinuation { continuation in
            SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: true) { content, error in
                if let content {
                    continuation.resume(returning: content)
                } else {
                    continuation.resume(throwing: error ?? ScreenCaptureError.captureFailed)
                }
            }
        }
    }

    private func captureImage(filter: SCContentFilter, configuration: SCStreamConfiguration) async throws -> CGImage {
        try await withCheckedThrowingContinuation { continuation in
            SCScreenshotManager.captureImage(contentFilter: filter, configuration: configuration) { image, error in
                if let image {
                    continuation.resume(returning: image)
                } else {
                    continuation.resume(throwing: error ?? ScreenCaptureError.captureFailed)
                }
            }
        }
    }

    private func pixelPoint(for appKitPoint: CGPoint, in screen: NSScreen) -> CGPoint? {
        let scale = screen.backingScaleFactor
        return CGPoint(
            x: (appKitPoint.x - screen.frame.minX) * scale,
            y: (screen.frame.maxY - appKitPoint.y) * scale
        )
    }

    private func pixelColor(in image: CGImage, at point: CGPoint) -> NSColor? {
        let x = max(0, min(image.width - 1, Int(point.x.rounded(.down))))
        let y = max(0, min(image.height - 1, Int(point.y.rounded(.down))))
        var pixel = [UInt8](repeating: 0, count: 4)
        guard let context = CGContext(
            data: &pixel,
            width: 1,
            height: 1,
            bitsPerComponent: 8,
            bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ) else {
            return nil
        }
        context.draw(image, in: CGRect(x: -x, y: y - image.height + 1, width: image.width, height: image.height))
        return NSColor(
            calibratedRed: CGFloat(pixel[0]) / 255,
            green: CGFloat(pixel[1]) / 255,
            blue: CGFloat(pixel[2]) / 255,
            alpha: CGFloat(pixel[3]) / 255
        )
    }
}

private extension NSScreen {
    var displayID: CGDirectDisplayID? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}

extension NSScreen {
    var craftDisplayID: CGDirectDisplayID? {
        deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID
    }
}

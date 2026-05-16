import AppKit
import SwiftUI

/// Floating panel that hosts the window picker.
final class AlwaysOnTopPickerWindow: NSPanel {
    static var shared: AlwaysOnTopPickerWindow?

    var onPick: ((WindowInfo) -> Void)?

    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 480),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        level = .floating
        sharingType = .none
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        hasShadow = false
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    func present() {
        let view = AlwaysOnTopPickerView(
            onPick: { [weak self] window in
                self?.onPick?(window)
                self?.dismiss()
            },
            onClose: { [weak self] in
                self?.dismiss()
            }
        )
        let host = NSHostingView(rootView: view)
        host.frame = NSRect(x: 0, y: 0, width: 460, height: 480)
        contentView = host

        if let screen = NSScreen.main {
            let origin = NSPoint(
                x: screen.frame.midX - 230,
                y: screen.frame.midY - 240
            )
            setFrameOrigin(origin)
        }
        makeKeyAndOrderFront(nil)
    }

    func dismiss() {
        orderOut(nil)
        AlwaysOnTopPickerWindow.shared = nil
    }
}

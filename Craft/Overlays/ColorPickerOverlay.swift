import AppKit

final class ColorPickerOverlay {
    var onColorPicked: ((NSColor, NSPoint) -> Void)?
    var onCancel: (() -> Void)?

    private var isActive = false

    func show() {
        guard !isActive else { return }
        isActive = true

        NSColorSampler().show { [weak self] nsColor in
            guard let self else { return }
            self.isActive = false
            guard let nsColor else {
                self.onCancel?()
                return
            }
            self.onColorPicked?(nsColor, NSEvent.mouseLocation)
        }
    }

    func cancel() {
        isActive = false
        onCancel?()
    }
}

// MagnifierWindow kept as stub so GlobalToolController compiles
final class MagnifierWindow: NSPanel {
    func updatePosition(_ point: NSPoint) {}
}

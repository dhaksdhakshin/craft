import SwiftUI
import AppKit

extension NSColor {
    var sRGBColor: NSColor {
        usingColorSpace(.sRGB) ?? self
    }

    var hexString: String {
        let color = sRGBColor
        return String(
            format: "#%02X%02X%02X",
            Int(round(color.redComponent * 255)),
            Int(round(color.greenComponent * 255)),
            Int(round(color.blueComponent * 255))
        )
    }

    var rgbString: String {
        let color = sRGBColor
        return "rgb(\(Int(round(color.redComponent * 255))), \(Int(round(color.greenComponent * 255))), \(Int(round(color.blueComponent * 255))))"
    }

    var hslString: String {
        let color = sRGBColor
        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        color.getHue(&h, saturation: &s, brightness: &b, alpha: nil)
        let l = (2 - s) * b / 2
        let sl = l == 0 || l == 1 ? 0 : s * b / (l < 0.5 ? l * 2 : 2 - l * 2)
        return "hsl(\(Int(h * 360)), \(Int(sl * 100))%, \(Int(l * 100))%)"
    }

    var hsbString: String {
        let color = sRGBColor
        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        color.getHue(&h, saturation: &s, brightness: &b, alpha: nil)
        return "hsb(\(Int(h * 360)), \(Int(s * 100))%, \(Int(b * 100))%)"
    }

    var readableName: String {
        let color = sRGBColor
        var h: CGFloat = 0
        var s: CGFloat = 0
        var b: CGFloat = 0
        color.getHue(&h, saturation: &s, brightness: &b, alpha: nil)
        let hue = h * 360

        if s < 0.1 {
            if b < 0.15 { return "Black" }
            if b > 0.85 { return "White" }
            return "Gray"
        }

        switch hue {
        case 0..<15: return "Red"
        case 15..<40: return b > 0.6 ? "Orange" : "Brown"
        case 40..<65: return "Yellow"
        case 65..<150: return "Green"
        case 150..<185: return "Teal"
        case 185..<255: return "Blue"
        case 255..<290: return "Indigo"
        case 290..<330: return "Purple"
        case 330..<345: return "Pink"
        default: return "Red"
        }
    }
}

final class ColorResultPanel: NSPanel {
    static let shared = ColorResultPanel()

    private init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 340, height: 300),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        level = .floating
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    func show(color: NSColor, near point: NSPoint) {
        let host = NSHostingView(rootView: ColorResultView(color: color.sRGBColor))
        host.frame = NSRect(x: 0, y: 0, width: 340, height: 300)
        contentView = host

        let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) ?? NSScreen.main
        var origin = NSPoint(x: point.x + 20, y: point.y - 320)
        if let frame = screen?.visibleFrame {
            if origin.x + 340 > frame.maxX {
                origin.x = point.x - 360
            }
            if origin.y < frame.minY {
                origin.y = point.y + 20
            }
        }
        setFrameOrigin(origin)
        orderFrontRegardless()
    }
}

private struct ColorResultView: View {
    let color: NSColor
    @State private var copiedItem: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "eyedropper")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Color.accentColor.gradient, in: RoundedRectangle(cornerRadius: 8))

                Text("Color Picker")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Button {
                    ColorResultPanel.shared.orderOut(nil)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .font(.system(size: 16))
                }
                .buttonStyle(.plain)
                .help("Close")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            Divider()

            HStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color(color))
                    .frame(width: 60, height: 60)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
                    )

                VStack(alignment: .leading, spacing: 4) {
                    Text(color.hexString)
                        .font(.system(size: 18, weight: .bold, design: .monospaced))
                    Text(color.readableName)
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                }

                Spacer()
                copyButton(color.hexString, label: "HEX")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)

            Divider()

            VStack(spacing: 0) {
                ForEach([("RGB", color.rgbString), ("HSL", color.hslString), ("HSB", color.hsbString)], id: \.0) { label, value in
                    HStack(spacing: 12) {
                        Text(label)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .leading)
                        Text(value)
                            .font(.system(size: 13, design: .monospaced))
                        Spacer()
                        copyButton(value, label: label)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)

                    if label != "HSB" {
                        Divider().padding(.leading, 16)
                    }
                }
            }
        }
        .frame(width: 340)
        .background(RoundedRectangle(cornerRadius: 14).fill(.ultraThickMaterial))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.primary.opacity(0.1), lineWidth: 1))
        .shadow(color: .black.opacity(0.2), radius: 20, x: 0, y: 8)
    }

    private func copyButton(_ text: String, label: String) -> some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copiedItem = label
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if copiedItem == label {
                    copiedItem = nil
                }
            }
        } label: {
            Image(systemName: copiedItem == label ? "checkmark" : "doc.on.doc")
                .foregroundStyle(copiedItem == label ? .green : .secondary)
                .font(.system(size: 13))
        }
        .buttonStyle(.plain)
        .help("Copy \(label)")
    }
}

struct ColorPickerToolView: View {
    @EnvironmentObject var appVM: AppViewModel
    @ObservedObject private var permissions = PermissionService.shared

    private var isEnabled: Bool {
        appVM.tools.first(where: { $0.name == "Color Picker" })?.isEnabled ?? false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 16) {
                    Image(systemName: "eyedropper")
                        .font(.system(size: 26))
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(Color.accentColor.gradient, in: RoundedRectangle(cornerRadius: 12))

                    VStack(alignment: .leading, spacing: 2) {
                        Text("Color Picker").font(.title2.bold())
                        Text("Pick any color from the screen").foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { isEnabled },
                        set: { _ in
                            if let tool = appVM.tools.first(where: { $0.name == "Color Picker" }) {
                                appVM.toggle(tool)
                            }
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.large)
                }
                .padding(.bottom, 20)

                Divider()

                sectionHeader("OVERVIEW")
                Text("Color Picker samples pixels from any visible macOS window or display and copies the selected HEX value automatically.")
                    .padding(.top, 8)

                sectionHeader("ACTIVATION")
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Default hotkey:")
                        Text("⌥⌘C")
                            .font(.system(.body, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(.quaternary, in: RoundedRectangle(cornerRadius: 6))
                    }

                    HStack(spacing: 10) {
                        Button {
                            startColorPicker()
                        } label: {
                            Label("Start Color Picker", systemImage: "scope")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!permissions.hasScreenRecording)

                        if !permissions.hasScreenRecording {
                            Button("Allow Screen Recording") {
                                PermissionService.shared.requestScreenRecordingPrompt()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding(.top, 8)

                if isEnabled && !permissions.missingGlobalToolPermissions.isEmpty {
                    PermissionWarningView(permissions: permissions.missingGlobalToolPermissions)
                        .padding(.top, 12)
                }

                sectionHeader("OUTPUT FORMATS")
                VStack(alignment: .leading, spacing: 4) {
                    Text("HEX    #FF5733")
                    Text("RGB    rgb(255, 87, 51)")
                    Text("HSL    hsl(11, 100%, 60%)")
                    Text("HSB    hsb(11, 80%, 100%)")
                }
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(.secondary)
                .padding(.top, 8)

                sectionHeader("HOW TO USE")
                Text("Press the hotkey. A crosshair cursor and magnifier appear. Move over any pixel and click to copy its color. Press Escape to cancel.")
                    .padding(.top, 8)
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear {
            permissions.refresh()
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.top, 20)
    }

    private func startColorPicker() {
        if !isEnabled, let tool = appVM.tools.first(where: { $0.name == "Color Picker" }) {
            appVM.toggle(tool)
        }
        GlobalToolController.shared.startColorPicker()
    }
}

struct PermissionWarningView: View {
    let permissions: [CraftPermission]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(permissions) { permission in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(permission.title) Permission Required")
                            .font(.system(size: 13, weight: .semibold))
                        Text(permission.message)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Button("Open System Settings") {
                            PermissionService.shared.openSettings(for: permission)
                        }
                        .font(.system(size: 12, weight: .medium))
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }
            }
        }
        .padding(14)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color.orange.opacity(0.3), lineWidth: 1)
        )
    }
}

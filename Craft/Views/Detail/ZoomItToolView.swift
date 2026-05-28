import SwiftUI
import AppKit

struct ZoomItToolView: View {
    @EnvironmentObject var appVM: AppViewModel
    @ObservedObject private var permissions = PermissionService.shared

    private var isEnabled: Bool {
        appVM.tools.first(where: { $0.name == "ZoomIt" })?.isEnabled ?? false
    }

    private var needsScreenRecording: Bool {
        !permissions.hasScreenRecording
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                Divider()
                quickControls
                permissionState
                usagePanel
            }
            .padding(32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { permissions.refresh() }
    }

    private var header: some View {
        HStack(spacing: 16) {
            Image(systemName: "plus.magnifyingglass")
                .font(.system(size: 28, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 60, height: 60)
                .background(Color.purple.gradient, in: RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 4) {
                Text("ZoomIt")
                    .font(.system(size: 24, weight: .bold))
                Text("Magnify the screen and mark it up live")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle("", isOn: Binding(
                get: { isEnabled },
                set: { _ in toggleZoomIt() }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.large)
        }
    }

    private var quickControls: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("CONTROLS")

            HStack(alignment: .top, spacing: 12) {
                Button {
                    startZooming()
                } label: {
                    Label("Start Zoom", systemImage: "plus.magnifyingglass")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut("=", modifiers: [.command, .option])

                Button {
                    GlobalToolController.shared.zoomOut()
                } label: {
                    Label("Step Back", systemImage: "minus.magnifyingglass")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .keyboardShortcut("-", modifiers: [.command, .option])

                Button {
                    GlobalToolController.shared.cancelActiveOverlays()
                } label: {
                    Label("Exit", systemImage: "xmark.circle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .keyboardShortcut(.escape, modifiers: [])
            }

            HStack(spacing: 8) {
                keyCap("⌥⌘=")
                Text("start or zoom in")
                    .foregroundStyle(.secondary)
                Spacer()
                keyCap("⌥⌘-")
                Text("zoom out")
                    .foregroundStyle(.secondary)
                Spacer()
                keyCap("Esc")
                Text("exit")
                    .foregroundStyle(.secondary)
            }
            .font(.system(size: 12))
        }
    }

    @ViewBuilder
    private var permissionState: some View {
        if isEnabled && needsScreenRecording {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .font(.system(size: 16))
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 6) {
                    Text("Screen Recording Permission Required")
                        .font(.system(size: 14, weight: .semibold))
                    Text("Required so ZoomIt can capture the display before magnifying it.")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                    Button("Open System Settings") {
                        PermissionService.shared.openSettings(for: .screenRecording)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .padding(.top, 2)
                }

                Spacer()
            }
            .padding(14)
            .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(Color.orange.opacity(0.35), lineWidth: 1)
            )
        }
    }

    private var usagePanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionHeader("OVERLAY")

            HStack(spacing: 12) {
                overlayFeature("minus.magnifyingglass", "Step down", "Use the on-screen - control or ⌥⌘-.")
                overlayFeature("plus.magnifyingglass", "Step up", "Use the on-screen + control or ⌥⌘=.")
                overlayFeature("xmark.circle", "Exit", "Click Exit on the overlay or press Esc.")
            }
        }
    }

    private func overlayFeature(_ icon: String, _ title: String, _ body: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(Color.accentColor)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
            Text(body)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .quaternaryLabelColor).opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
    }

    private func toggleZoomIt() {
        if let tool = appVM.tools.first(where: { $0.name == "ZoomIt" }) {
            appVM.toggle(tool)
        }
    }

    private func startZooming() {
        if !isEnabled {
            toggleZoomIt()
        }
        GlobalToolController.shared.zoomIn()
    }

    private func keyCap(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Color(nsColor: .quaternaryLabelColor).opacity(0.55), in: RoundedRectangle(cornerRadius: 6))
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.secondary)
            .tracking(0.5)
    }
}

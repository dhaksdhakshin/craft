import SwiftUI
import AppKit

struct ScreenRulerToolView: View {
    @EnvironmentObject var appVM: AppViewModel
    @ObservedObject private var permissions = PermissionService.shared

    private var isEnabled: Bool {
        appVM.tools.first(where: { $0.name == "Screen Ruler" })?.isEnabled ?? false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 16) {
                    Image(systemName: "ruler")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(Color.blue.gradient, in: RoundedRectangle(cornerRadius: 14))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Screen Ruler")
                            .font(.system(size: 24, weight: .bold))
                        Text("Measure pixel distances on your screen")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { isEnabled },
                        set: { _ in
                            if let tool = appVM.tools.first(where: { $0.name == "Screen Ruler" }) {
                                appVM.toggle(tool)
                            }
                        }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.large)
                }
                .padding(.bottom, 24)

                Divider()

                sectionHeader("OVERVIEW")
                Text("Screen Ruler measures pixel distances anywhere on your screen. It captures a snapshot when activated and snaps to detected UI element edges automatically.")
                    .font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)

                sectionHeader("ACTIVATION")
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Text("Default hotkey:")
                            .font(.system(size: 14))
                        Text("⌥⌘R")
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color(nsColor: .quaternaryLabelColor).opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
                    }

                    HStack(spacing: 10) {
                        Button {
                            startScreenRuler()
                        } label: {
                            Label("Start Screen Ruler", systemImage: "ruler")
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
                .padding(.top, 10)

                if isEnabled && !permissions.missingGlobalToolPermissions.isEmpty {
                    PermissionWarningView(permissions: permissions.missingGlobalToolPermissions)
                        .padding(.top, 12)
                }

                sectionHeader("MODES")
                VStack(alignment: .leading, spacing: 8) {
                    modeRow(icon: "square.dashed", title: "Bounds", description: "Detects element bounds on all sides")
                    modeRow(icon: "plus", title: "Cross", description: "Horizontal + vertical measurement at cursor")
                    modeRow(icon: "minus", title: "Horizontal", description: "Width of element under cursor")
                    modeRow(icon: "rectangle.portrait", title: "Vertical", description: "Height of element under cursor")
                }
                .padding(.top, 10)

                sectionHeader("HOW TO USE")
                Text("Press the hotkey to capture and freeze the screen. A floating toolbar appears at the top — switch modes, adjust tolerance with scroll. The red ruler snaps to detected edges as you move. Press Escape or click X to exit.")
                    .font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
            .padding(32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { permissions.refresh() }
    }

    private func modeRow(icon: String, title: String, description: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Color.blue.opacity(0.6), in: RoundedRectangle(cornerRadius: 6))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(description).font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.secondary)
            .tracking(0.5)
            .padding(.top, 24)
    }

    private func startScreenRuler() {
        if !isEnabled, let tool = appVM.tools.first(where: { $0.name == "Screen Ruler" }) {
            appVM.toggle(tool)
        }
        GlobalToolController.shared.startScreenRuler()
    }
}

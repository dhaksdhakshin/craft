import SwiftUI
import AppKit

struct AlwaysOnTopToolView: View {
    @EnvironmentObject var appVM: AppViewModel
    @ObservedObject private var permissions = PermissionService.shared
    @ObservedObject private var manager = AlwaysOnTopManager.shared

    private var isEnabled: Bool {
        appVM.tools.first(where: { $0.name == "Always On Top" })?.isEnabled ?? false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 16) {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(Color.pink.gradient, in: RoundedRectangle(cornerRadius: 14))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Always On Top")
                            .font(.system(size: 24, weight: .bold))
                        Text("Keep any window floating above the rest")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { isEnabled },
                        set: { _ in
                            if let tool = appVM.tools.first(where: { $0.name == "Always On Top" }) {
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
                Text("Pin any open window so it stays on top of everything else. Two modes give you different trade-offs depending on whether you need to see pinned windows over full-screen apps.")
                    .font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)

                sectionHeader("MODE")
                VStack(spacing: 10) {
                    ForEach(AlwaysOnTopMode.allCases) { mode in
                        modeRow(mode)
                    }
                }
                .padding(.top, 10)

                sectionHeader("ACTIVATION")
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Text("Open picker / unpin frontmost:")
                            .font(.system(size: 14))
                        keyCap("⌥⌘W")
                    }

                    HStack(spacing: 10) {
                        Button {
                            openPicker()
                        } label: {
                            Label("Open Window Picker", systemImage: "pin")
                        }
                        .buttonStyle(.borderedProminent)

                        if !manager.pinnedWindowIDs.isEmpty {
                            Button("Unpin All (\(manager.pinnedWindowIDs.count))") {
                                manager.unpinAll()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding(.top, 10)

                sectionHeader("REQUIREMENTS")
                VStack(alignment: .leading, spacing: 8) {
                    permissionRow(
                        title: "Accessibility",
                        granted: permissions.hasAccessibility,
                        action: { PermissionService.shared.requestAccessibilityPrompt() },
                        note: "Required in both modes — Craft uses it to find and reposition windows."
                    )
                    permissionRow(
                        title: "Screen Recording",
                        granted: permissions.hasScreenRecording,
                        action: { PermissionService.shared.requestScreenRecordingPrompt() },
                        note: "Required only in Mirror mode for live capture."
                    )
                }
                .padding(.top, 10)

                sectionHeader("HOW TO USE")
                VStack(alignment: .leading, spacing: 8) {
                    Text("• Press ⌥⌘W to open the picker.")
                    Text("• Click any window to pin it on top.")
                    Text("• Pin multiple windows — each stays up independently.")
                    Text("• In Mirror mode, drag the top strip of the mirror to move the source window.")
                    Text("• In Raise mode, drag the real title bar like normal.")
                    Text("• Press ⌥⌘W with a pinned window in front to unpin it.")
                }
                .font(.system(size: 14))
                .padding(.top, 10)
            }
            .padding(32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { permissions.refresh() }
    }

    // MARK: - Mode row

    private func modeRow(_ mode: AlwaysOnTopMode) -> some View {
        let selected = manager.mode == mode
        return Button {
            manager.mode = mode
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selected ? Color.accentColor : .secondary)
                    .font(.system(size: 16))
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 4) {
                    Text(mode.rawValue)
                        .font(.system(size: 14, weight: .semibold))
                    Text(mode.description)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(selected ? Color.accentColor.opacity(0.10) : Color(nsColor: .quaternaryLabelColor).opacity(0.25))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(selected ? Color.accentColor.opacity(0.5) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Permission row

    private func permissionRow(title: String, granted: Bool, action: @escaping () -> Void, note: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: granted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .foregroundStyle(granted ? .green : .orange)
                .font(.system(size: 16))
                .padding(.top, 1)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 13, weight: .semibold))
                Text(note)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if !granted {
                Button("Grant", action: action)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
            }
        }
        .padding(12)
        .background(Color(nsColor: .quaternaryLabelColor).opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
    }

    private func keyCap(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color(nsColor: .quaternaryLabelColor).opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.secondary)
            .tracking(0.5)
            .padding(.top, 24)
    }

    private func openPicker() {
        if !isEnabled, let tool = appVM.tools.first(where: { $0.name == "Always On Top" }) {
            appVM.toggle(tool)
        }
        GlobalToolController.shared.toggleAlwaysOnTop()
    }
}

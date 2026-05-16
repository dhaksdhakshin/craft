import SwiftUI
import AppKit

struct ZoomItToolView: View {
    @EnvironmentObject var appVM: AppViewModel
    @ObservedObject private var permissions = PermissionService.shared

    private var isEnabled: Bool {
        appVM.tools.first(where: { $0.name == "ZoomIt" })?.isEnabled ?? false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 16) {
                    Image(systemName: "plus.magnifyingglass")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(Color.purple.gradient, in: RoundedRectangle(cornerRadius: 14))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("ZoomIt")
                            .font(.system(size: 24, weight: .bold))
                        Text("Zoom into your screen and annotate live")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { isEnabled },
                        set: { _ in
                            if let tool = appVM.tools.first(where: { $0.name == "ZoomIt" }) {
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
                Text("ZoomIt magnifies your screen around the cursor for presentations and demos. Move the cursor to pan and click-drag to draw red annotations on top.")
                    .font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)

                sectionHeader("ACTIVATION")
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Text("Zoom in / start:")
                            .font(.system(size: 14))
                        keyCap("⌥⌘=")
                    }
                    HStack(spacing: 8) {
                        Text("Zoom out / exit:")
                            .font(.system(size: 14))
                        keyCap("⌥⌘-")
                    }
                }
                .padding(.top, 10)

                if isEnabled && !permissions.missingGlobalToolPermissions.isEmpty {
                    PermissionWarningView(permissions: permissions.missingGlobalToolPermissions)
                        .padding(.top, 12)
                }

                sectionHeader("HOW TO USE")
                VStack(alignment: .leading, spacing: 8) {
                    Text("• Press ⌥⌘= to start zooming. Each press increases zoom by 0.5×.")
                    Text("• Move the cursor to pan around the magnified view.")
                    Text("• Click and drag to draw annotations on top.")
                    Text("• Press ⌥⌘- to decrease zoom; below the minimum it exits.")
                    Text("• Press Escape to exit instantly.")
                }
                .font(.system(size: 14))
                .padding(.top, 10)
            }
            .padding(32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { permissions.refresh() }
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
}

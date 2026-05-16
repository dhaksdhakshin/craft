import SwiftUI
import AppKit

struct WorkspacesToolView: View {
    @EnvironmentObject var appVM: AppViewModel
    @ObservedObject private var permissions = PermissionService.shared
    @ObservedObject private var service = WorkspaceService.shared
    @State private var newName = ""
    @State private var editingID: UUID?
    @State private var editName = ""
    @State private var showingSaveSheet = false

    private var isEnabled: Bool {
        appVM.tools.first(where: { $0.name == "Workspaces" })?.isEnabled ?? false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Header
                HStack(spacing: 16) {
                    Image(systemName: "square.grid.2x2")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(Color.orange.gradient, in: RoundedRectangle(cornerRadius: 14))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Workspaces")
                            .font(.system(size: 24, weight: .bold))
                        Text("Save and restore window layouts")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { isEnabled },
                        set: { _ in
                            if let tool = appVM.tools.first(where: { $0.name == "Workspaces" }) {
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
                Text("Snapshot your current window layout as a named workspace, then restore it any time — even if apps were closed. Workspaces relaunches missing apps and positions every window to its saved frame.")
                    .font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)

                sectionHeader("REQUIREMENTS")
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: permissions.hasAccessibility ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(permissions.hasAccessibility ? .green : .orange)
                        .font(.system(size: 16))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Accessibility").font(.system(size: 13, weight: .semibold))
                        Text("Required to read and set window positions on other apps.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if !permissions.hasAccessibility {
                        Button("Grant") {
                            PermissionService.shared.requestAccessibilityPrompt()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                    }
                }
                .padding(12)
                .background(Color(nsColor: .quaternaryLabelColor).opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
                .padding(.top, 10)

                // Save current layout
                sectionHeader("SAVE CURRENT LAYOUT")
                HStack(spacing: 10) {
                    TextField("Workspace name…", text: $newName)
                        .textFieldStyle(.roundedBorder)
                    Button {
                        saveWorkspace()
                    } label: {
                        Label("Save", systemImage: "square.and.arrow.down")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !permissions.hasAccessibility)
                }
                .padding(.top, 10)

                // Restoring indicator
                if service.isRestoring {
                    HStack(spacing: 10) {
                        ProgressView()
                            .controlSize(.small)
                        Text(service.restoreStatus ?? "Restoring…")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.blue.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))
                    .padding(.top, 12)
                }

                // Saved workspaces list
                sectionHeader("SAVED WORKSPACES")
                if service.workspaces.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "tray")
                            .font(.system(size: 28))
                            .foregroundStyle(.tertiary)
                        Text("No workspaces saved yet")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                        Text("Arrange your windows, then save the layout above.")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 24)
                } else {
                    VStack(spacing: 8) {
                        ForEach(service.workspaces) { workspace in
                            workspaceRow(workspace)
                        }
                    }
                    .padding(.top, 10)
                }
            }
            .padding(32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { permissions.refresh() }
    }

    // MARK: - Workspace row

    private func workspaceRow(_ workspace: Workspace) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(.orange)
                    .frame(width: 32, height: 32)
                    .background(Color.orange.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))

                VStack(alignment: .leading, spacing: 2) {
                    if editingID == workspace.id {
                        TextField("Name", text: $editName, onCommit: {
                            service.rename(workspace, to: editName)
                            editingID = nil
                        })
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 13, weight: .semibold))
                    } else {
                        Text(workspace.name)
                            .font(.system(size: 13, weight: .semibold))
                    }
                    Text("\(workspace.windows.count) windows • \(workspace.appCount) apps • \(timeAgo(workspace.updatedAt))")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                // Actions
                HStack(spacing: 6) {
                    Button {
                        service.restore(workspace)
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                    .help("Restore")
                    .disabled(service.isRestoring || !permissions.hasAccessibility)

                    Menu {
                        Button("Rename") {
                            editingID = workspace.id
                            editName = workspace.name
                        }
                        Button("Overwrite with Current Layout") {
                            service.overwrite(workspace)
                        }
                        Divider()
                        Button("Delete", role: .destructive) {
                            service.delete(workspace)
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 12, weight: .medium))
                    }
                    .menuStyle(.borderlessButton)
                    .frame(width: 24)
                }
            }
            .padding(12)
        }
        .background(Color(nsColor: .quaternaryLabelColor).opacity(0.2), in: RoundedRectangle(cornerRadius: 10))
    }

    // MARK: - Helpers

    private func saveWorkspace() {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        service.saveCurrentLayout(name: name)
        newName = ""
    }

    private func timeAgo(_ date: Date) -> String {
        let interval = Date().timeIntervalSince(date)
        if interval < 60 { return "just now" }
        if interval < 3600 { return "\(Int(interval / 60))m ago" }
        if interval < 86400 { return "\(Int(interval / 3600))h ago" }
        let days = Int(interval / 86400)
        if days == 1 { return "yesterday" }
        return "\(days)d ago"
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.secondary)
            .tracking(0.5)
            .padding(.top, 24)
    }
}

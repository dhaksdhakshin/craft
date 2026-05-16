import AppKit
import Combine
import ApplicationServices

@MainActor
final class WorkspaceService: ObservableObject {
    static let shared = WorkspaceService()

    @Published private(set) var workspaces: [Workspace] = []
    @Published private(set) var isRestoring = false
    @Published private(set) var restoreStatus: String?

    private let storeURL: URL = {
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = support.appendingPathComponent("Craft", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("workspaces.json")
    }()

    private init() {
        load()
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: storeURL) else { return }
        if let decoded = try? JSONDecoder().decode([Workspace].self, from: data) {
            workspaces = decoded.sorted { $0.updatedAt > $1.updatedAt }
        }
    }

    private func save() {
        do {
            let data = try JSONEncoder().encode(workspaces)
            try data.write(to: storeURL, options: .atomic)
        } catch {
            // Ignore — non-critical
        }
    }

    // MARK: - Save / Update / Delete

    @discardableResult
    func saveCurrentLayout(name: String) -> Workspace {
        let snapshot = captureCurrentWindows()
        let workspace = Workspace(name: name, windows: snapshot)
        workspaces.insert(workspace, at: 0)
        save()
        return workspace
    }

    func overwrite(_ workspace: Workspace) {
        guard let i = workspaces.firstIndex(where: { $0.id == workspace.id }) else { return }
        var updated = workspace
        updated.windows = captureCurrentWindows()
        updated.updatedAt = Date()
        workspaces[i] = updated
        // Re-sort by updated time
        workspaces.sort { $0.updatedAt > $1.updatedAt }
        save()
    }

    func rename(_ workspace: Workspace, to newName: String) {
        guard let i = workspaces.firstIndex(where: { $0.id == workspace.id }) else { return }
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        workspaces[i].name = trimmed
        workspaces[i].updatedAt = Date()
        save()
    }

    func delete(_ workspace: Workspace) {
        workspaces.removeAll { $0.id == workspace.id }
        save()
    }

    // MARK: - Capture

    private func captureCurrentWindows() -> [WorkspaceWindow] {
        let windows = WindowEnumerationService.shared.listWindows()
        return windows.map { info in
            WorkspaceWindow(
                bundleID: info.appBundleID,
                appName: info.appName,
                title: info.title,
                frame: info.frame
            )
        }
    }

    // MARK: - Restore

    func restore(_ workspace: Workspace) {
        guard !isRestoring else { return }
        isRestoring = true
        restoreStatus = "Launching apps…"

        Task {
            await performRestore(workspace)
            await MainActor.run {
                self.isRestoring = false
                self.restoreStatus = nil
            }
        }
    }

    private func performRestore(_ workspace: Workspace) async {
        // 1. Group target windows by bundle ID (or app name fallback)
        let bundleIDs = Set(workspace.windows.compactMap { $0.bundleID })

        // 2. Launch any apps that aren't running
        for bundleID in bundleIDs {
            let isRunning = NSWorkspace.shared.runningApplications.contains {
                $0.bundleIdentifier == bundleID
            }
            if !isRunning, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
                let config = NSWorkspace.OpenConfiguration()
                config.activates = false
                config.addsToRecentItems = false
                _ = try? await NSWorkspace.shared.openApplication(at: url, configuration: config)
            }
        }

        // 3. Wait for apps to register their windows. Try up to 10 times with 400ms delay.
        await MainActor.run { self.restoreStatus = "Positioning windows…" }
        for _ in 0..<10 {
            try? await Task.sleep(nanoseconds: 400_000_000)
            let allFound = await MainActor.run {
                self.applyPositions(workspace)
            }
            if allFound { break }
        }

        // Final pass to catch any stragglers
        try? await Task.sleep(nanoseconds: 200_000_000)
        await MainActor.run {
            _ = self.applyPositions(workspace)
            self.restoreStatus = "Done"
        }
    }

    /// Applies positions for as many windows as we can find. Returns true once every saved window has been placed.
    @discardableResult
    private func applyPositions(_ workspace: Workspace) -> Bool {
        let liveWindows = WindowEnumerationService.shared.listWindows()
        var placedCount = 0

        for saved in workspace.windows {
            if let live = matchLive(saved: saved, in: liveWindows) {
                _ = WindowEnumerationService.shared.setFrame(live, to: saved.frame)
                placedCount += 1
            }
        }
        return placedCount == workspace.windows.count
    }

    /// Find the best live match for a saved window: prefer same bundleID + same title,
    /// fall back to bundleID alone, then app name.
    private func matchLive(saved: WorkspaceWindow, in live: [WindowInfo]) -> WindowInfo? {
        // 1. Exact bundleID + title
        if let bundleID = saved.bundleID,
           let match = live.first(where: { $0.appBundleID == bundleID && $0.title == saved.title }) {
            return match
        }
        // 2. Same bundleID, any title (just pick first)
        if let bundleID = saved.bundleID,
           let match = live.first(where: { $0.appBundleID == bundleID }) {
            return match
        }
        // 3. App name match
        if let match = live.first(where: { $0.appName == saved.appName && $0.title == saved.title }) {
            return match
        }
        if let match = live.first(where: { $0.appName == saved.appName }) {
            return match
        }
        return nil
    }
}

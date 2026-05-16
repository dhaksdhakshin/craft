import Foundation

/// A saved snapshot of one window's identity and position.
struct WorkspaceWindow: Codable, Hashable, Identifiable {
    var id: UUID
    var bundleID: String?
    var appName: String
    var title: String
    /// Frame in Quartz (top-left origin) coordinates.
    var frame: CGRect

    init(id: UUID = UUID(), bundleID: String?, appName: String, title: String, frame: CGRect) {
        self.id = id
        self.bundleID = bundleID
        self.appName = appName
        self.title = title
        self.frame = frame
    }
}

/// A named collection of windows representing a saved layout.
struct Workspace: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var createdAt: Date
    var updatedAt: Date
    var windows: [WorkspaceWindow]

    init(id: UUID = UUID(), name: String, windows: [WorkspaceWindow]) {
        self.id = id
        self.name = name
        self.createdAt = Date()
        self.updatedAt = Date()
        self.windows = windows
    }

    var appCount: Int {
        Set(windows.compactMap { $0.bundleID ?? $0.appName }).count
    }
}

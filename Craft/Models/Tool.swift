import Foundation

enum ToolCategory: String {
    case windowManagement = "Window Management"
    case screenTools = "Screen Tools"
}

struct ToolSection: Hashable {
    let title: String
    let body: String
}

struct Tool: Identifiable, Hashable {
    let id: UUID
    let name: String
    let icon: String
    let description: String
    let category: ToolCategory
    let sections: [ToolSection]
    var isEnabled: Bool

    static func == (lhs: Tool, rhs: Tool) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

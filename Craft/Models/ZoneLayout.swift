import Foundation
import CoreGraphics

/// A single zone within a layout, expressed as fractional coordinates (0–1).
struct Zone: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    /// Fractional rect within the screen (0,0 = top-left, 1,1 = bottom-right)
    var rect: CGRect

    init(id: UUID = UUID(), name: String = "", rect: CGRect) {
        self.id = id
        self.name = name
        self.rect = rect
    }
}

/// A named layout containing multiple zones.
struct ZoneLayout: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var zones: [Zone]
    var isBuiltIn: Bool

    init(id: UUID = UUID(), name: String, zones: [Zone], isBuiltIn: Bool = false) {
        self.id = id
        self.name = name
        self.zones = zones
        self.isBuiltIn = isBuiltIn
    }

    var zoneCount: Int { zones.count }

    // MARK: - Built-in layouts

    static let builtInLayouts: [ZoneLayout] = [
        twoColumns, threeColumns, fourColumns,
        twoRows, threeRows,
        grid2x2, grid3x3,
        focusLeft, focusRight, wideCenter
    ]

    static let twoColumns = ZoneLayout(name: "Two Columns", zones: [
        Zone(name: "1", rect: CGRect(x: 0, y: 0, width: 0.5, height: 1)),
        Zone(name: "2", rect: CGRect(x: 0.5, y: 0, width: 0.5, height: 1)),
    ], isBuiltIn: true)

    static let threeColumns = ZoneLayout(name: "Three Columns", zones: [
        Zone(name: "1", rect: CGRect(x: 0, y: 0, width: 1.0/3, height: 1)),
        Zone(name: "2", rect: CGRect(x: 1.0/3, y: 0, width: 1.0/3, height: 1)),
        Zone(name: "3", rect: CGRect(x: 2.0/3, y: 0, width: 1.0/3, height: 1)),
    ], isBuiltIn: true)

    static let fourColumns = ZoneLayout(name: "Four Columns", zones: [
        Zone(name: "1", rect: CGRect(x: 0, y: 0, width: 0.25, height: 1)),
        Zone(name: "2", rect: CGRect(x: 0.25, y: 0, width: 0.25, height: 1)),
        Zone(name: "3", rect: CGRect(x: 0.5, y: 0, width: 0.25, height: 1)),
        Zone(name: "4", rect: CGRect(x: 0.75, y: 0, width: 0.25, height: 1)),
    ], isBuiltIn: true)

    static let twoRows = ZoneLayout(name: "Two Rows", zones: [
        Zone(name: "1", rect: CGRect(x: 0, y: 0, width: 1, height: 0.5)),
        Zone(name: "2", rect: CGRect(x: 0, y: 0.5, width: 1, height: 0.5)),
    ], isBuiltIn: true)

    static let threeRows = ZoneLayout(name: "Three Rows", zones: [
        Zone(name: "1", rect: CGRect(x: 0, y: 0, width: 1, height: 1.0/3)),
        Zone(name: "2", rect: CGRect(x: 0, y: 1.0/3, width: 1, height: 1.0/3)),
        Zone(name: "3", rect: CGRect(x: 0, y: 2.0/3, width: 1, height: 1.0/3)),
    ], isBuiltIn: true)

    static let grid2x2 = ZoneLayout(name: "2×2 Grid", zones: [
        Zone(name: "1", rect: CGRect(x: 0, y: 0, width: 0.5, height: 0.5)),
        Zone(name: "2", rect: CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5)),
        Zone(name: "3", rect: CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5)),
        Zone(name: "4", rect: CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)),
    ], isBuiltIn: true)

    static let grid3x3 = ZoneLayout(name: "3×3 Grid", zones: (0..<9).map { i in
        let col = CGFloat(i % 3)
        let row = CGFloat(i / 3)
        return Zone(name: "\(i + 1)", rect: CGRect(x: col / 3, y: row / 3, width: 1.0/3, height: 1.0/3))
    }, isBuiltIn: true)

    static let focusLeft = ZoneLayout(name: "Focus Left", zones: [
        Zone(name: "1", rect: CGRect(x: 0, y: 0, width: 2.0/3, height: 1)),
        Zone(name: "2", rect: CGRect(x: 2.0/3, y: 0, width: 1.0/3, height: 1)),
    ], isBuiltIn: true)

    static let focusRight = ZoneLayout(name: "Focus Right", zones: [
        Zone(name: "1", rect: CGRect(x: 0, y: 0, width: 1.0/3, height: 1)),
        Zone(name: "2", rect: CGRect(x: 1.0/3, y: 0, width: 2.0/3, height: 1)),
    ], isBuiltIn: true)

    static let wideCenter = ZoneLayout(name: "Wide Center", zones: [
        Zone(name: "1", rect: CGRect(x: 0, y: 0, width: 0.2, height: 1)),
        Zone(name: "2", rect: CGRect(x: 0.2, y: 0, width: 0.6, height: 1)),
        Zone(name: "3", rect: CGRect(x: 0.8, y: 0, width: 0.2, height: 1)),
    ], isBuiltIn: true)
}

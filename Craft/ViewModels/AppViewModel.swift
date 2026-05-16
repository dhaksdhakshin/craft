import Foundation
import Combine

@MainActor
final class AppViewModel: ObservableObject {
    @Published var tools: [Tool]
    @Published var selectedTool: Tool?

    init() {
        tools = Self.mockTools()
        selectedTool = tools.first
        syncTools()
    }

    func toggle(_ tool: Tool) {
        GlobalToolController.shared.cancelActiveOverlays()
        guard let i = tools.firstIndex(of: tool) else { return }
        tools[i].isEnabled.toggle()
        if selectedTool == tool { selectedTool = tools[i] }
        syncTools()
    }

    private func syncTools() {
        GlobalToolController.shared.setColorPickerEnabled(tools.first(where: { $0.name == "Color Picker" })?.isEnabled ?? false)
        GlobalToolController.shared.setTextExtractorEnabled(tools.first(where: { $0.name == "Text Extractor" })?.isEnabled ?? false)
        GlobalToolController.shared.setScreenRulerEnabled(tools.first(where: { $0.name == "Screen Ruler" })?.isEnabled ?? false)
        GlobalToolController.shared.setZoomItEnabled(tools.first(where: { $0.name == "ZoomIt" })?.isEnabled ?? false)
        GlobalToolController.shared.setAlwaysOnTopEnabled(tools.first(where: { $0.name == "Always On Top" })?.isEnabled ?? false)
        GlobalToolController.shared.setCropAndLockEnabled(tools.first(where: { $0.name == "Crop and Lock" })?.isEnabled ?? false)
        GlobalToolController.shared.setFancyZonesEnabled(tools.first(where: { $0.name == "FancyZones" })?.isEnabled ?? false)
    }

    var categories: [ToolCategory] {
        var seen = Set<String>()
        return tools.compactMap { t in
            seen.insert(t.category.rawValue).inserted ? t.category : nil
        }
    }

    func tools(for category: ToolCategory) -> [Tool] {
        tools.filter { $0.category == category }
    }

    private static func mockTools() -> [Tool] {[
        Tool(id: UUID(), name: "FancyZones", icon: "rectangle.split.3x1",
             description: "Snap windows into custom layout zones",
             category: .windowManagement,
             sections: [
                ToolSection(title: "OVERVIEW", body: "Define custom layout zones on your screen and snap windows into them by dragging. Zones appear only when you drag, leaving your desktop uncluttered."),
                ToolSection(title: "REQUIREMENTS", body: "Accessibility permission — required to move and resize windows."),
                ToolSection(title: "ACTIVATION", body: "Drag any window to see zones.\nCycle layouts: ⌥⌘Z"),
                ToolSection(title: "HOW TO USE", body: "Enable FancyZones, then drag any window. The zone overlay appears. Drop the window on a zone to snap it. Press ⌥⌘Z to cycle through layouts."),
             ], isEnabled: false),
        Tool(id: UUID(), name: "Always On Top", icon: "pin.fill",
             description: "Keep any window floating above the rest",
             category: .windowManagement,
             sections: [
                ToolSection(title: "OVERVIEW", body: "Pin any window so it stays on top. Mirror mode floats a live copy that survives full-screen apps; Raise mode keeps the real window on top within its desktop."),
                ToolSection(title: "REQUIREMENTS", body: "Accessibility — required in both modes.\nScreen Recording — required for Mirror mode."),
                ToolSection(title: "ACTIVATION", body: "Default hotkey: ⌥⌘W\nOpens the window picker, or unpins the frontmost pinned window."),
                ToolSection(title: "HOW TO USE", body: "Press ⌥⌘W to open the picker. Click any window to pin it. Press ⌥⌘W again with a pinned window in front to unpin it."),
             ], isEnabled: false),
        Tool(id: UUID(), name: "Workspaces", icon: "square.grid.2x2",
             description: "Save and restore window layouts",
             category: .windowManagement,
             sections: [
                ToolSection(title: "OVERVIEW", body: "Snapshot your current window layout as a named workspace, then restore it any time — even if apps were closed."),
                ToolSection(title: "REQUIREMENTS", body: "Accessibility permission — required to read and set window positions."),
                ToolSection(title: "HOW TO USE", body: "Arrange windows → Save Current Layout → give it a name. Click Restore to bring it back. Workspaces relaunches missing apps and positions every window."),
             ], isEnabled: false),
        Tool(id: UUID(), name: "Crop and Lock", icon: "crop",
             description: "Crop any window into a live floating thumbnail",
             category: .windowManagement,
             sections: [
                ToolSection(title: "OVERVIEW", body: "Crop any part of any window into a small floating thumbnail that updates live. Perfect for keeping an eye on a chart, video, terminal output, or chat."),
                ToolSection(title: "REQUIREMENTS", body: "macOS 13 Ventura or later.\nScreen Recording permission."),
                ToolSection(title: "ACTIVATION", body: "Default hotkey: ⌘⌃⇧T"),
                ToolSection(title: "HOW TO USE", body: "Press the hotkey → pick a window → drag to select the crop region → a live thumbnail appears. You can have several thumbnails open at once."),
             ], isEnabled: false),
        Tool(id: UUID(), name: "Color Picker", icon: "eyedropper",
             description: "Pick any color from the screen",
             category: .screenTools,
             sections: [
                ToolSection(title: "OVERVIEW", body: "Sample any pixel on screen and copy the color value to your clipboard in HEX, RGB, or HSL."),
                ToolSection(title: "ACTIVATION", body: "Default hotkey: ⌥⌘C"),
                ToolSection(title: "OUTPUT FORMATS", body: "HEX  #FF5733\nRGB  rgb(255, 87, 51)\nHSL  hsl(11, 100%, 60%)"),
             ], isEnabled: true),
        Tool(id: UUID(), name: "Text Extractor", icon: "text.viewfinder",
             description: "Copy text from anywhere on your screen",
             category: .screenTools,
             sections: [
                ToolSection(title: "OVERVIEW", body: "Text Extractor uses macOS Vision OCR to copy text from anywhere on your screen — images, PDFs, apps without text selection, or even video frames."),
                ToolSection(title: "REQUIREMENTS", body: "macOS 13 Ventura or later (Vision framework VNRecognizeTextRequest)."),
                ToolSection(title: "ACTIVATION", body: "Default hotkey: ⌥⌘T"),
                ToolSection(title: "HOW TO USE", body: "Press the hotkey, drag a rectangle over the text you want, release. The recognized text is copied to your clipboard automatically."),
             ], isEnabled: false),
        Tool(id: UUID(), name: "Screen Ruler", icon: "ruler",
             description: "Measure pixel distances on your screen",
             category: .screenTools,
             sections: [
                ToolSection(title: "OVERVIEW", body: "Screen Ruler measures pixel distances anywhere on your screen with edge-snapping for precise UI measurements."),
                ToolSection(title: "ACTIVATION", body: "Default hotkey: ⌥⌘R"),
                ToolSection(title: "MODES", body: "Bounds  Detect element bounds\nCross   Cross-hair measurement\nHorizontal  Horizontal ruler\nVertical    Vertical ruler"),
                ToolSection(title: "HOW TO USE", body: "Press the hotkey to activate. Use the toolbar to switch modes. The ruler snaps to detected edges automatically. Adjust tolerance for sensitivity. Press Escape to exit."),
             ], isEnabled: false),
        Tool(id: UUID(), name: "ZoomIt", icon: "plus.magnifyingglass",
             description: "Zoom into your screen and annotate live",
             category: .screenTools,
             sections: [
                ToolSection(title: "OVERVIEW", body: "ZoomIt magnifies your screen around the cursor for presentations and demos. Draw on top of the zoomed view to highlight or annotate."),
                ToolSection(title: "ACTIVATION", body: "Zoom In: ⌥⌘=\nZoom Out: ⌥⌘-"),
                ToolSection(title: "HOW TO USE", body: "Press ⌥⌘= to start zooming. Each press increases zoom by 0.5×. Press ⌥⌘- to decrease zoom; below the minimum it exits. While active, click and drag to draw annotations. Press Escape to exit."),
             ], isEnabled: false),
    ]}
}

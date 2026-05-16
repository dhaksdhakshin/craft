import SwiftUI

struct DetailView: View {
    @EnvironmentObject var vm: AppViewModel

    var body: some View {
        if let tool = vm.selectedTool {
            switch tool.name {
            case "Color Picker":
                ColorPickerToolView()
            case "Text Extractor":
                TextExtractorToolView()
            case "Screen Ruler":
                ScreenRulerToolView()
            case "ZoomIt":
                ZoomItToolView()
            case "Always On Top":
                AlwaysOnTopToolView()
            case "FancyZones":
                FancyZonesToolView()
            case "Workspaces":
                WorkspacesToolView()
            case "Crop and Lock":
                CropAndLockToolView()
            default:
                ToolDetailView(tool: tool)
            }
        } else {
            ContentUnavailableView("Select a Tool", systemImage: "sidebar.left")
        }
    }
}

private struct ToolDetailView: View {
    @EnvironmentObject var vm: AppViewModel
    let tool: Tool

    private var liveEnabled: Bool {
        vm.tools.first(where: { $0.id == tool.id })?.isEnabled ?? false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center, spacing: 16) {
                    Image(systemName: tool.icon)
                        .font(.system(size: 28))
                        .foregroundStyle(.white)
                        .frame(width: 56, height: 56)
                        .background(Color.accentColor.gradient, in: RoundedRectangle(cornerRadius: 14))
                    Text(tool.name).font(.title.bold())
                    Spacer()
                    Toggle("", isOn: Binding(
                        get: { liveEnabled },
                        set: { _ in vm.toggle(tool) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(.large)
                }
                .padding(.bottom, 8)

                Text(tool.description).foregroundStyle(.secondary).padding(.bottom, 24)
                Divider()

                ForEach(tool.sections, id: \.title) { section in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(section.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.top, 20)
                        Text(section.body).fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(28)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

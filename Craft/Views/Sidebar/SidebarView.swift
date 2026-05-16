import SwiftUI

struct SidebarView: View {
    @EnvironmentObject var vm: AppViewModel
    @State private var search = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Logo + App Name header
            HStack(spacing: 12) {
                Image("AppLogo")
                    .resizable()
                    .frame(width: 36, height: 36)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                Text("Craft")
                    .font(.title2.bold())
            }
            .padding(.horizontal, 16)
            .padding(.top, 20)
            .padding(.bottom, 12)

            // Search
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search modules...", text: $search)
                    .textFieldStyle(.plain)
            }
            .padding(8)
            .background(.quaternary, in: RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 12)
            .padding(.bottom, 8)

            // Tool list
            List(selection: $vm.selectedTool) {
                ForEach(vm.categories, id: \.rawValue) { category in
                    Section(category.rawValue) {
                        ForEach(vm.tools(for: category).filter { matches($0) }) { tool in
                            SidebarRow(tool: tool).tag(tool)
                        }
                    }
                }
            }
            .listStyle(.sidebar)
        }
    }

    private func matches(_ tool: Tool) -> Bool {
        search.isEmpty || tool.name.localizedCaseInsensitiveContains(search)
    }
}

private struct SidebarRow: View {
    @EnvironmentObject var vm: AppViewModel
    let tool: Tool

    var body: some View {
        HStack {
            Label(tool.name, systemImage: tool.icon)
            Spacer()
            Toggle("", isOn: Binding(
                get: { vm.tools.first(where: { $0.id == tool.id })?.isEnabled ?? false },
                set: { _ in vm.toggle(tool) }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.mini)
        }
    }
}

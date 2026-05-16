import SwiftUI

struct ContentView: View {
    @StateObject private var vm = AppViewModel()
    @ObservedObject private var globalTools = GlobalToolController.shared

    var body: some View {
        NavigationSplitView {
            SidebarView()
                .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 300)
        } detail: {
            DetailView()
                .navigationTitle("Craft")
        }
        .environmentObject(vm)
        .frame(minWidth: 780, minHeight: 500)
        .overlay(alignment: .top) {
            if let activeMode = globalTools.activeMode {
                ActiveGlobalToolBanner(mode: activeMode.rawValue) {
                    GlobalToolController.shared.cancelActiveOverlays()
                }
                .padding(.top, 14)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }
}

private struct ActiveGlobalToolBanner: View {
    let mode: String
    let cancel: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "scope")
            Text("\(mode) active")
                .font(.system(size: 13, weight: .semibold))
            Text("Press Esc to cancel")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            Button("Cancel", action: cancel)
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.regularMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.18), radius: 12, y: 4)
    }
}

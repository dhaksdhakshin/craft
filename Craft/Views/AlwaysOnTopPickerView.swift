import SwiftUI
import AppKit

struct AlwaysOnTopPickerView: View {
    @ObservedObject var manager: AlwaysOnTopManager = .shared
    @State private var windows: [WindowInfo] = []
    @State private var search = ""
    let onPick: (WindowInfo) -> Void
    let onClose: () -> Void

    private var grouped: [(String, [WindowInfo])] {
        let filtered = windows.filter {
            search.isEmpty
            || $0.appName.localizedCaseInsensitiveContains(search)
            || $0.title.localizedCaseInsensitiveContains(search)
        }
        let dict = Dictionary(grouping: filtered, by: { $0.appName })
        return dict.keys.sorted().map { ($0, dict[$0] ?? []) }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Image(systemName: "pin.fill")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Color.pink.gradient, in: RoundedRectangle(cornerRadius: 7))
                Text("Pin a Window")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Button {
                    onClose()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .font(.system(size: 16))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)

            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(.secondary)
                TextField("Search apps and windows…", text: $search)
                    .textFieldStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(nsColor: .quaternaryLabelColor).opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 16)
            .padding(.bottom, 8)

            Divider()

            if windows.isEmpty {
                VStack(spacing: 8) {
                    ProgressView()
                    Text("Listing windows…")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(40)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(grouped, id: \.0) { app, wins in
                            VStack(alignment: .leading, spacing: 4) {
                                Text(app.uppercased())
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundStyle(.secondary)
                                    .tracking(0.6)
                                    .padding(.horizontal, 16)
                                    .padding(.bottom, 2)
                                ForEach(wins) { win in
                                    Button { onPick(win) } label: {
                                        windowRow(win)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 12)
                }
            }
        }
        .frame(width: 460, height: 480)
        .background(RoundedRectangle(cornerRadius: 16).fill(.ultraThickMaterial))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        .shadow(color: .black.opacity(0.3), radius: 28, x: 0, y: 10)
        .onAppear { reload() }
    }

    private func windowRow(_ window: WindowInfo) -> some View {
        let pinned = manager.isPinned(window.id)
        return HStack(spacing: 12) {
            if let icon = window.icon {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 22, height: 22)
            } else {
                Image(systemName: "macwindow")
                    .font(.system(size: 14))
                    .frame(width: 22, height: 22)
                    .foregroundStyle(.secondary)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(window.displayTitle.isEmpty ? window.appName : window.displayTitle)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                Text("\(Int(window.frame.width)) × \(Int(window.frame.height))")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if pinned {
                Label("Pinned", systemImage: "pin.fill")
                    .labelStyle(.iconOnly)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.pink)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
        .background(
            pinned
                ? Color.pink.opacity(0.10)
                : Color.clear
        )
    }

    private func reload() {
        windows = WindowEnumerationService.shared.listWindows()
    }
}

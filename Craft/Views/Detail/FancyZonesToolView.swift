import SwiftUI
import AppKit

struct FancyZonesToolView: View {
    @EnvironmentObject var appVM: AppViewModel
    @ObservedObject private var permissions = PermissionService.shared
    @ObservedObject private var service = FancyZonesService.shared

    private var isEnabled: Bool {
        appVM.tools.first(where: { $0.name == "FancyZones" })?.isEnabled ?? false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                // Header
                HStack(spacing: 16) {
                    Image(systemName: "rectangle.split.3x1")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(Color.indigo.gradient, in: RoundedRectangle(cornerRadius: 14))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("FancyZones")
                            .font(.system(size: 24, weight: .bold))
                        Text("Snap windows into custom layout zones")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { isEnabled },
                        set: { _ in
                            if let tool = appVM.tools.first(where: { $0.name == "FancyZones" }) {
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

                // Settings toggles
                sectionHeader("SETTINGS")
                VStack(spacing: 12) {
                    settingToggle("Show zone numbers in overlay", isOn: $service.showNumbers)
                    settingToggle("Activate on drag", isOn: $service.activateOnDrag)
                }
                .padding(.top, 10)
                .onChange(of: service.showNumbers) { _, _ in service.save() }
                .onChange(of: service.activateOnDrag) { _, _ in service.save() }

                // Shortcuts
                sectionHeader("SHORTCUTS")
                HStack(spacing: 8) {
                    Text("Cycle layouts:")
                        .font(.system(size: 14))
                    keyCap("⌥⌘Z")
                }
                .padding(.top, 10)

                // Zone layouts
                sectionHeader("ZONE LAYOUTS")
                Text("Create multiple named layouts and switch between them. The active layout (●) is used when snapping windows.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.top, 6)

                VStack(spacing: 6) {
                    ForEach(Array(service.layouts.enumerated()), id: \.element.id) { index, layout in
                        layoutRow(layout, index: index)
                    }
                }
                .padding(.top, 10)

                Button {
                    let newLayout = ZoneLayout(name: "Custom Layout", zones: [
                        Zone(name: "1", rect: CGRect(x: 0, y: 0, width: 0.5, height: 1)),
                        Zone(name: "2", rect: CGRect(x: 0.5, y: 0, width: 0.5, height: 1)),
                    ])
                    service.addLayout(newLayout)
                } label: {
                    Label("Add Layout", systemImage: "plus")
                        .font(.system(size: 13, weight: .medium))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.blue)
                .padding(.top, 12)

                // Layout preview
                if let active = service.activeLayout {
                    sectionHeader(active.name)
                    HStack {
                        Text("\(active.zoneCount) zone(s)")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Spacer()
                    }
                    .padding(.top, 4)

                    ZonePreview(layout: active)
                        .frame(height: 200)
                        .padding(.top, 8)

                    Text("Drag to draw zones • Double-click layout name to rename • Click × to remove a zone")
                        .font(.system(size: 11))
                        .foregroundStyle(.tertiary)
                        .padding(.top, 6)
                }
            }
            .padding(32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { permissions.refresh() }
    }

    // MARK: - Layout row

    private func layoutRow(_ layout: ZoneLayout, index: Int) -> some View {
        let isActive = index == service.activeLayoutIndex
        return HStack(spacing: 10) {
            Button {
                service.setActive(index: index)
            } label: {
                Image(systemName: isActive ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isActive ? .blue : .secondary)
                    .font(.system(size: 14))
            }
            .buttonStyle(.plain)

            Text(layout.name)
                .font(.system(size: 13, weight: isActive ? .semibold : .regular))

            Text("\(layout.zoneCount)")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(Color(nsColor: .quaternaryLabelColor).opacity(0.5), in: RoundedRectangle(cornerRadius: 4))

            Spacer()

            if !layout.isBuiltIn {
                Button {
                    service.deleteLayout(at: index)
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.vertical, 6)
        .padding(.horizontal, 10)
        .background(
            isActive ? Color.blue.opacity(0.08) : Color.clear,
            in: RoundedRectangle(cornerRadius: 8)
        )
    }

    // MARK: - Helpers

    private func settingToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
            .font(.system(size: 13))
            .toggleStyle(.switch)
            .controlSize(.small)
    }

    private func keyCap(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 14, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color(nsColor: .quaternaryLabelColor).opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.secondary)
            .tracking(0.5)
            .padding(.top, 24)
    }
}

// MARK: - Zone Preview (visual grid)

struct ZonePreview: View {
    let layout: ZoneLayout

    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(nsColor: .quaternaryLabelColor).opacity(0.3))

                ForEach(layout.zones) { zone in
                    let rect = CGRect(
                        x: zone.rect.minX * geo.size.width + 4,
                        y: zone.rect.minY * geo.size.height + 4,
                        width: zone.rect.width * geo.size.width - 8,
                        height: zone.rect.height * geo.size.height - 8
                    )
                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.blue.opacity(0.15))
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Color.blue.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
                        Text(zone.name.isEmpty ? "\(layout.zones.firstIndex(of: zone)! + 1)" : zone.name)
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(Color.blue.opacity(0.7))
                    }
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
                }
            }
        }
    }
}

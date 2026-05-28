import SwiftUI
import AppKit

struct FancyZonesToolView: View {
    @EnvironmentObject var appVM: AppViewModel
    @ObservedObject private var permissions = PermissionService.shared
    @ObservedObject private var service = FancyZonesService.shared

    private let layoutColumns = [
        GridItem(.adaptive(minimum: 170, maximum: 240), spacing: 10, alignment: .top)
    ]

    private var isEnabled: Bool {
        appVM.tools.first(where: { $0.name == "FancyZones" })?.isEnabled ?? false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                Divider()
                controls
                layoutPicker
                activeLayoutPreview
            }
            .padding(32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { permissions.refresh() }
    }

    private var header: some View {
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
                set: { _ in toggleFancyZones() }
            ))
            .labelsHidden()
            .toggleStyle(.switch)
            .controlSize(.large)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("CONTROLS")

            HStack(alignment: .top, spacing: 12) {
                settingsPanel
                shortcutPanel
            }
        }
    }

    private var settingsPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Overlay")
                .font(.system(size: 13, weight: .semibold))

            settingToggle("Show zone numbers", isOn: $service.showNumbers)
            settingToggle("Show zones while dragging", isOn: $service.activateOnDrag)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .quaternaryLabelColor).opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
        .onChange(of: service.showNumbers) { _, _ in service.save() }
        .onChange(of: service.activateOnDrag) { _, _ in service.save() }
    }

    private var shortcutPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Cycle Layout")
                .font(.system(size: 13, weight: .semibold))

            HStack(spacing: 8) {
                keyCap("⌥⌘Z")
                keyCap("⌃⌥⌘Z")
                Spacer(minLength: 0)
            }

            Button {
                service.cycleLayout()
            } label: {
                Label("Cycle Now", systemImage: "arrow.triangle.2.circlepath")
            }
            .buttonStyle(.bordered)
            .keyboardShortcut("z", modifiers: [.command, .option])
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .quaternaryLabelColor).opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
    }

    private var layoutPicker: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                sectionHeader("LAYOUTS")
                Spacer()
                Button {
                    addLayout()
                } label: {
                    Label("Add Layout", systemImage: "plus")
                        .font(.system(size: 13, weight: .medium))
                }
                .buttonStyle(.bordered)
            }

            LazyVGrid(columns: layoutColumns, alignment: .leading, spacing: 10) {
                ForEach(Array(service.layouts.enumerated()), id: \.element.id) { index, layout in
                    layoutTile(layout, index: index)
                }
            }
        }
    }

    private var activeLayoutPreview: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let active = service.activeLayout {
                HStack(alignment: .firstTextBaseline) {
                    sectionHeader(active.name.uppercased())
                    Spacer()
                    Text("\(active.zoneCount) zones")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                }

                ZonePreview(layout: active)
                    .frame(height: 220)

                Text("The active layout is used when you drop a dragged window onto the overlay.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func layoutTile(_ layout: ZoneLayout, index: Int) -> some View {
        let isActive = index == service.activeLayoutIndex

        return Button {
            service.setActive(index: index)
        } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: isActive ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isActive ? Color.accentColor : .secondary)
                    Text(layout.name)
                        .font(.system(size: 13, weight: isActive ? .semibold : .medium))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }

                MiniZonePreview(layout: layout)
                    .frame(height: 62)

                HStack {
                    Text("\(layout.zoneCount) zones")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !layout.isBuiltIn {
                        Button {
                            service.deleteLayout(at: index)
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: 11, weight: .semibold))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isActive ? Color.accentColor.opacity(0.10) : Color(nsColor: .quaternaryLabelColor).opacity(0.22),
                in: RoundedRectangle(cornerRadius: 10)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(isActive ? Color.accentColor.opacity(0.55) : Color.clear, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func toggleFancyZones() {
        if let tool = appVM.tools.first(where: { $0.name == "FancyZones" }) {
            appVM.toggle(tool)
        }
    }

    private func addLayout() {
        let newLayout = ZoneLayout(name: "Custom Layout", zones: [
            Zone(name: "1", rect: CGRect(x: 0, y: 0, width: 0.5, height: 1)),
            Zone(name: "2", rect: CGRect(x: 0.5, y: 0, width: 0.5, height: 1)),
        ])
        service.addLayout(newLayout)
    }

    private func settingToggle(_ title: String, isOn: Binding<Bool>) -> some View {
        Toggle(title, isOn: isOn)
            .font(.system(size: 13))
            .toggleStyle(.switch)
            .controlSize(.small)
    }

    private func keyCap(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Color(nsColor: .quaternaryLabelColor).opacity(0.55), in: RoundedRectangle(cornerRadius: 6))
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.secondary)
            .tracking(0.5)
    }
}

// MARK: - Zone Preview

struct ZonePreview: View {
    let layout: ZoneLayout

    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(Color(nsColor: .quaternaryLabelColor).opacity(0.3))

                ForEach(layout.zones) { zone in
                    let rect = previewRect(for: zone, in: geo.size, inset: 6)
                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.blue.opacity(0.15))
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(Color.blue.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [5, 3]))
                        Text(zoneLabel(zone))
                            .font(.system(size: 18, weight: .bold))
                            .foregroundStyle(Color.blue.opacity(0.7))
                    }
                    .frame(width: max(rect.width, 0), height: max(rect.height, 0))
                    .position(x: rect.midX, y: rect.midY)
                }
            }
        }
    }

    private func previewRect(for zone: Zone, in size: CGSize, inset: CGFloat) -> CGRect {
        CGRect(
            x: zone.rect.minX * size.width + inset,
            y: zone.rect.minY * size.height + inset,
            width: zone.rect.width * size.width - inset * 2,
            height: zone.rect.height * size.height - inset * 2
        )
    }

    private func zoneLabel(_ zone: Zone) -> String {
        zone.name.isEmpty ? "\(layout.zones.firstIndex(of: zone).map { $0 + 1 } ?? 1)" : zone.name
    }
}

private struct MiniZonePreview: View {
    let layout: ZoneLayout

    var body: some View {
        GeometryReader { geo in
            ZStack {
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(nsColor: .windowBackgroundColor).opacity(0.7))

                ForEach(layout.zones) { zone in
                    let rect = CGRect(
                        x: zone.rect.minX * geo.size.width + 3,
                        y: zone.rect.minY * geo.size.height + 3,
                        width: zone.rect.width * geo.size.width - 6,
                        height: zone.rect.height * geo.size.height - 6
                    )

                    RoundedRectangle(cornerRadius: 4)
                        .fill(Color.blue.opacity(0.16))
                        .overlay(
                            RoundedRectangle(cornerRadius: 4)
                                .strokeBorder(Color.blue.opacity(0.36), lineWidth: 1)
                        )
                        .frame(width: max(rect.width, 0), height: max(rect.height, 0))
                        .position(x: rect.midX, y: rect.midY)
                }
            }
        }
    }
}

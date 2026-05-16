import AppKit
import Combine

@MainActor
final class FancyZonesService: ObservableObject {
    static let shared = FancyZonesService()

    @Published var layouts: [ZoneLayout] = []
    @Published var activeLayoutIndex: Int = 0
    @Published var windowGap: CGFloat = 6
    @Published var showNumbers: Bool = true
    @Published var activateOnDrag: Bool = true

    var activeLayout: ZoneLayout? {
        guard !layouts.isEmpty, activeLayoutIndex < layouts.count else { return nil }
        return layouts[activeLayoutIndex]
    }

    private let storeURL: URL = {
        let fm = FileManager.default
        let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = support.appendingPathComponent("Craft", isDirectory: true)
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("fancyzones.json")
    }()

    private init() {
        load()
        if layouts.isEmpty {
            layouts = ZoneLayout.builtInLayouts
            save()
        }
        activeLayoutIndex = UserDefaults.standard.integer(forKey: "FancyZones.ActiveIndex")
        windowGap = CGFloat(UserDefaults.standard.double(forKey: "FancyZones.Gap").nonZero ?? 6)
        showNumbers = UserDefaults.standard.object(forKey: "FancyZones.ShowNumbers") as? Bool ?? true
        activateOnDrag = UserDefaults.standard.object(forKey: "FancyZones.ActivateOnDrag") as? Bool ?? true
    }

    // MARK: - Persistence

    private func load() {
        guard let data = try? Data(contentsOf: storeURL),
              let decoded = try? JSONDecoder().decode([ZoneLayout].self, from: data) else { return }
        layouts = decoded
    }

    func save() {
        try? JSONEncoder().encode(layouts).write(to: storeURL, options: .atomic)
        UserDefaults.standard.set(activeLayoutIndex, forKey: "FancyZones.ActiveIndex")
        UserDefaults.standard.set(Double(windowGap), forKey: "FancyZones.Gap")
        UserDefaults.standard.set(showNumbers, forKey: "FancyZones.ShowNumbers")
        UserDefaults.standard.set(activateOnDrag, forKey: "FancyZones.ActivateOnDrag")
    }

    // MARK: - Layout management

    func cycleLayout() {
        guard !layouts.isEmpty else { return }
        activeLayoutIndex = (activeLayoutIndex + 1) % layouts.count
        save()
    }

    func setActive(index: Int) {
        guard index >= 0, index < layouts.count else { return }
        activeLayoutIndex = index
        save()
    }

    func addLayout(_ layout: ZoneLayout) {
        layouts.append(layout)
        save()
    }

    func deleteLayout(at index: Int) {
        guard index >= 0, index < layouts.count else { return }
        layouts.remove(at: index)
        if activeLayoutIndex >= layouts.count {
            activeLayoutIndex = max(0, layouts.count - 1)
        }
        save()
    }

    // MARK: - Zone resolution

    /// Converts a fractional zone rect to an absolute screen rect (Quartz coordinates).
    func absoluteRect(for zone: Zone, on screen: NSScreen) -> CGRect {
        let visibleFrame = screen.visibleFrame
        let mainHeight = NSScreen.screens.map { $0.frame.maxY }.max() ?? 0
        // Convert AppKit visibleFrame to Quartz
        let quartzY = mainHeight - visibleFrame.maxY
        let gap = windowGap

        return CGRect(
            x: visibleFrame.minX + zone.rect.minX * visibleFrame.width + gap,
            y: quartzY + zone.rect.minY * visibleFrame.height + gap,
            width: zone.rect.width * visibleFrame.width - gap * 2,
            height: zone.rect.height * visibleFrame.height - gap * 2
        )
    }

    /// Converts a fractional zone rect to AppKit coordinates for overlay display.
    func appKitRect(for zone: Zone, on screen: NSScreen) -> CGRect {
        let visibleFrame = screen.visibleFrame
        let gap = windowGap
        return CGRect(
            x: visibleFrame.minX + zone.rect.minX * visibleFrame.width + gap,
            y: visibleFrame.minY + (1 - zone.rect.minY - zone.rect.height) * visibleFrame.height + gap,
            width: zone.rect.width * visibleFrame.width - gap * 2,
            height: zone.rect.height * visibleFrame.height - gap * 2
        )
    }

    /// Returns the zone under the given AppKit point, if any.
    func zoneAt(point: NSPoint, on screen: NSScreen) -> Zone? {
        guard let layout = activeLayout else { return nil }
        for zone in layout.zones {
            let rect = appKitRect(for: zone, on: screen)
            if rect.contains(point) { return zone }
        }
        return nil
    }

    /// Snaps a window to a zone.
    func snap(window: WindowInfo, to zone: Zone, on screen: NSScreen) {
        let frame = absoluteRect(for: zone, on: screen)
        WindowEnumerationService.shared.setFrame(window, to: frame)
    }
}

private extension Double {
    var nonZero: Double? { self == 0 ? nil : self }
}

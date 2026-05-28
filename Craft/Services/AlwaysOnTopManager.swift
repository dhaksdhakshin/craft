import AppKit
import Combine

enum AlwaysOnTopMode: String, CaseIterable, Identifiable {
    case mirror = "Mirror"
    case raise = "Raise"
    var id: String { rawValue }

    var description: String {
        switch self {
        case .mirror: "Floats a live copy that stays above every desktop and full-screen app."
        case .raise: "Keeps the real window on top within its own desktop. Lighter on battery."
        }
    }
}

@MainActor
final class AlwaysOnTopManager: ObservableObject {
    static let shared = AlwaysOnTopManager()

    @Published var mode: AlwaysOnTopMode = .mirror {
        didSet {
            if oldValue != mode { reapplyAll() }
            UserDefaults.standard.set(mode.rawValue, forKey: "AlwaysOnTop.Mode")
        }
    }

    @Published private(set) var pinnedWindowIDs: Set<CGWindowID> = []

    private var mirrorWindows: [CGWindowID: AlwaysOnTopMirrorWindow] = [:]
    private var raiseTimer: Timer?
    private var pinnedSources: [CGWindowID: WindowInfo] = [:]

    private init() {
        if let stored = UserDefaults.standard.string(forKey: "AlwaysOnTop.Mode"),
           let mode = AlwaysOnTopMode(rawValue: stored) {
            self.mode = mode
        }
    }

    // MARK: - Pin / unpin

    func isPinned(_ id: CGWindowID) -> Bool {
        pinnedWindowIDs.contains(id)
    }

    func togglePin(for window: WindowInfo) {
        if isPinned(window.id) {
            unpin(windowID: window.id)
        } else {
            pin(window)
        }
    }

    func pin(_ window: WindowInfo) {
        guard !pinnedWindowIDs.contains(window.id) else { return }
        pinnedWindowIDs.insert(window.id)
        pinnedSources[window.id] = window

        switch mode {
        case .mirror:
            let mirror = AlwaysOnTopMirrorWindow(source: window)
            mirror.orderFrontRegardless()
            mirrorWindows[window.id] = mirror
        case .raise:
            startRaiseTimerIfNeeded()
        }
    }

    func unpin(windowID id: CGWindowID) {
        pinnedWindowIDs.remove(id)
        pinnedSources.removeValue(forKey: id)
        mirrorWindows[id]?.close()
        mirrorWindows.removeValue(forKey: id)
        if pinnedWindowIDs.isEmpty {
            stopRaiseTimer()
        }
    }

    /// Unpins the frontmost pinned window. Returns true if one was unpinned.
    @discardableResult
    func unpinFrontmost() -> Bool {
        // Use the most recently activated app's main window if it's pinned
        guard let frontApp = NSWorkspace.shared.frontmostApplication else { return false }
        for (id, info) in pinnedSources where info.pid == frontApp.processIdentifier {
            unpin(windowID: id)
            return true
        }
        // Fallback: unpin the first one
        if let first = pinnedWindowIDs.first {
            unpin(windowID: first)
            return true
        }
        return false
    }

    func unpinAll() {
        for id in Array(pinnedWindowIDs) { unpin(windowID: id) }
    }

    // MARK: - Mode change

    private func reapplyAll() {
        let snapshot = pinnedSources
        unpinAll()
        for (_, info) in snapshot {
            pin(info)
        }
    }

    // MARK: - Raise mode polling

    private func startRaiseTimerIfNeeded() {
        guard raiseTimer == nil else { return }
        raiseTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in
            Task { @MainActor [weak self] in
                self?.tickRaise()
            }
        }
    }

    private func stopRaiseTimer() {
        raiseTimer?.invalidate()
        raiseTimer = nil
    }

    private func tickRaise() {
        for (_, info) in pinnedSources {
            WindowEnumerationService.shared.raise(info)
        }
    }
}

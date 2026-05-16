import SwiftUI
import AppKit

@main
struct CraftApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    init() {
        _ = GlobalToolController.shared
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = statusItem?.button {
            if let img = NSImage(named: "MenuBarIcon") {
                img.isTemplate = true
                img.size = NSSize(width: 18, height: 18)
                button.image = img
            }
        }
        
        // Build the menu
        let menu = NSMenu()
        menu.autoenablesItems = false
        
        // Quick Actions header
        let quickActionsHeader = NSMenuItem(title: "Quick Actions", action: nil, keyEquivalent: "")
        quickActionsHeader.isEnabled = false
        menu.addItem(quickActionsHeader)
        
        let colorPickerItem = makeMenuItem(
            title: "Color Picker",
            symbol: "eyedropper",
            action: #selector(startColorPicker),
            key: "C",
            modifiers: [.command, .option]
        )
        menu.addItem(colorPickerItem)
        
        let textExtractorItem = makeMenuItem(
            title: "Text Extractor",
            symbol: "text.viewfinder",
            action: #selector(startTextExtractor),
            key: "T",
            modifiers: [.command, .option]
        )
        menu.addItem(textExtractorItem)
        
        let screenRulerItem = makeMenuItem(
            title: "Screen Ruler",
            symbol: "ruler",
            action: #selector(startScreenRuler),
            key: "R",
            modifiers: [.command, .option]
        )
        menu.addItem(screenRulerItem)
        
        let zoomItItem = makeMenuItem(
            title: "ZoomIt",
            symbol: "plus.magnifyingglass",
            action: #selector(startZoomIt),
            key: "=",
            modifiers: [.command, .option]
        )
        menu.addItem(zoomItItem)
        
        let alwaysOnTopItem = makeMenuItem(
            title: "Always On Top",
            symbol: "pin.fill",
            action: #selector(toggleAlwaysOnTop),
            key: "W",
            modifiers: [.command, .option]
        )
        menu.addItem(alwaysOnTopItem)
        
        let cropAndLockItem = makeMenuItem(
            title: "Crop and Lock",
            symbol: "crop",
            action: #selector(startCropAndLock),
            key: "T",
            modifiers: [.command, .control, .shift]
        )
        menu.addItem(cropAndLockItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // Open Craft (settings)
        let openCraftItem = makeMenuItem(
            title: "Open Craft…",
            symbol: "slider.horizontal.3",
            action: #selector(openSettings),
            key: ",",
            modifiers: .command
        )
        menu.addItem(openCraftItem)
        
        menu.addItem(NSMenuItem.separator())
        
        // Quit
        let quitItem = makeMenuItem(
            title: "Quit Craft",
            symbol: nil,
            action: #selector(quitApp),
            key: "Q",
            modifiers: .command
        )
        menu.addItem(quitItem)
        
        statusItem?.menu = menu
    }

    private func makeMenuItem(
        title: String,
        symbol: String?,
        action: Selector,
        key: String,
        modifiers: NSEvent.ModifierFlags
    ) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = self
        if let symbol {
            let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
            item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)?
                .withSymbolConfiguration(config)
        }
        return item
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        // Don't quit when window is closed — keep running in menu bar
        return false
    }
    
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        // Reopen window when clicking dock icon
        if !flag {
            openSettings()
        }
        return true
    }

    @objc private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.canBecomeMain }) {
            window.makeKeyAndOrderFront(nil)
        }
    }
    
    @objc private func startColorPicker() {
        GlobalToolController.shared.startColorPicker()
    }
    
    @objc private func startTextExtractor() {
        GlobalToolController.shared.startTextExtractor()
    }
    
    @objc private func startScreenRuler() {
        GlobalToolController.shared.startScreenRuler()
    }
    
    @objc private func startZoomIt() {
        GlobalToolController.shared.zoomIn()
    }
    
    @objc private func toggleAlwaysOnTop() {
        GlobalToolController.shared.toggleAlwaysOnTop()
    }
    
    @objc private func startCropAndLock() {
        GlobalToolController.shared.startCropAndLock()
    }
    
    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}

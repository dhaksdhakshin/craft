# Craft

<p align="center">
  <img src="Craft/Assets.xcassets/AppLogo.imageset/logo_white.png" alt="Craft logo" width="160" />
</p>

<p align="center">
  <b>A native macOS toolkit of small, sharp utilities — inspired by Microsoft PowerToys, built with SwiftUI.</b>
</p>

<p align="center">
  <img alt="platform" src="https://img.shields.io/badge/platform-macOS%2013%2B-blue" />
  <img alt="swift" src="https://img.shields.io/badge/swift-5.9-orange" />
  <img alt="ui" src="https://img.shields.io/badge/UI-SwiftUI%20%2B%20AppKit-purple" />
</p>

---

## Overview

Craft lives in your menu bar and gives you a set of focused, hotkey-driven utilities for window management and screen work. Each tool is independent — toggle on what you need, ignore the rest.

## Preview

> Replace these placeholders with real screenshots of the app.

| Settings window | Menu bar |
| --- | --- |
| ![Settings window](docs/screenshots/settings.png) | ![Menu bar](docs/screenshots/menubar.png) |

| FancyZones | Color Picker | Screen Ruler |
| --- | --- | --- |
| ![FancyZones](docs/screenshots/fancyzones.png) | ![Color Picker](docs/screenshots/colorpicker.png) | ![Screen Ruler](docs/screenshots/ruler.png) |

## Tools

### Window Management
- **FancyZones** — Define custom layout zones and snap windows into them by dragging. Cycle layouts with `⌥⌘Z`.
- **Always On Top** — Pin any window above the rest. Mirror mode floats a live copy that survives full-screen apps. Hotkey: `⌥⌘W`.
- **Workspaces** — Snapshot the current window layout as a named workspace and restore it later. Relaunches missing apps and repositions everything.
- **Crop and Lock** — Crop any region of any window into a small live floating thumbnail. Hotkey: `⌘⌃⇧T`.

### Screen Tools
- **Color Picker** — Sample any pixel and copy as HEX, RGB, or HSL. Hotkey: `⌥⌘C`.
- **Text Extractor** — Drag a rectangle, get the text. Powered by Vision OCR. Hotkey: `⌥⌘T`.
- **Screen Ruler** — Pixel-perfect on-screen ruler with edge snapping. Hotkey: `⌥⌘R`.
- **ZoomIt** — Magnify around the cursor and draw annotations live. Zoom in `⌥⌘=`, zoom out `⌥⌘-`.

## Default Hotkeys

| Tool            | Shortcut    |
| --------------- | ----------- |
| Color Picker    | `⌥⌘C`       |
| Text Extractor  | `⌥⌘T`       |
| Screen Ruler    | `⌥⌘R`       |
| ZoomIt In / Out | `⌥⌘=` / `⌥⌘-` |
| Always On Top   | `⌥⌘W`       |
| FancyZones cycle| `⌥⌘Z`       |
| Crop and Lock   | `⌘⌃⇧T`      |
| Open Craft      | `⌘,`        |

## Requirements

- macOS 13 Ventura or later
- Xcode 15 or later (to build from source)
- Permissions, granted on first use:
  - **Accessibility** — required for window movement, FancyZones, Always On Top, Workspaces
  - **Screen Recording** — required for Crop and Lock and Always On Top mirror mode

## Getting Started

```bash
git clone https://github.com/dhaksdhakshin/craft.git
cd craft
open Craft.xcodeproj
```

Then in Xcode: select the `Craft` scheme and press `⌘R`.

## Project Structure

```
Craft/
├── Craft/
│   ├── CraftApp.swift           # App entry, menu bar, AppDelegate
│   ├── ContentView.swift        # Main split view
│   ├── Models/                  # Tool, Workspace, ZoneLayout
│   ├── ViewModels/              # AppViewModel, HotkeyManager
│   ├── Services/                # Global controllers, OCR, capture, permissions
│   ├── Overlays/                # Transparent NSWindow overlays per tool
│   ├── Views/
│   │   ├── Sidebar/             # Tool list
│   │   └── Detail/              # Per-tool settings panels
│   └── Assets.xcassets
└── Craft.xcodeproj
```

## Architecture Notes

- **SwiftUI for the settings window**, AppKit for menu bar, hotkeys, and overlay windows.
- Each tool has a dedicated `*Overlay` (transparent `NSWindow`) and a backing service.
- `GlobalToolController` is the single entry point invoked from the menu bar, the sidebar toggles, and `HotkeyManager` global hotkeys.
- `PermissionService` handles Accessibility and Screen Recording permission prompts.
- OCR uses Apple's Vision framework (`VNRecognizeTextRequest`); screen capture uses `ScreenCaptureKit`.

## Roadmap

- [ ] Custom keyboard shortcuts per tool
- [ ] Multi-display zone support for FancyZones
- [ ] Export/import workspace layouts
- [ ] Localization

## License

MIT — see [LICENSE](LICENSE) if present, otherwise add one.

echo "x" >> README.md
git add README.md
git commit -m "chore: pair commit" -m "" -m "Co-authored-by: Divith <divithselvam23@gmail.com>"
git push


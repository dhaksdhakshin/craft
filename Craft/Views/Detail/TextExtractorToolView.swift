import SwiftUI
import AppKit

final class TextResultPanel: NSPanel {
    static let shared = TextResultPanel()

    private init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 320),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        level = .floating
        isMovableByWindowBackground = true
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    func show(text: String) {
        let host = NSHostingView(rootView: TextResultView(text: text))
        host.frame = NSRect(x: 0, y: 0, width: 420, height: 320)
        contentView = host

        if let screen = NSScreen.main {
            setFrameOrigin(NSPoint(x: screen.frame.midX - 210, y: screen.frame.midY - 160))
        }
        orderFrontRegardless()
    }
}

private struct TextResultView: View {
    let text: String
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                Image(systemName: "text.viewfinder")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(Color.red.gradient, in: RoundedRectangle(cornerRadius: 8))

                Text("Extracted Text")
                    .font(.system(size: 16, weight: .semibold))
                Spacer()
                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copied = false
                    }
                } label: {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .foregroundStyle(copied ? .green : .secondary)
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
                .help("Copy to clipboard")

                Button {
                    TextResultPanel.shared.orderOut(nil)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(.secondary)
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
                .help("Close")
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)

            Divider()

            ScrollView {
                if text.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "doc.text.magnifyingglass")
                            .font(.system(size: 40))
                            .foregroundStyle(.tertiary)
                        Text("No text recognized")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(.secondary)
                        Text("Try selecting a clearer area with visible text")
                            .font(.system(size: 12))
                            .foregroundStyle(.tertiary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(24)
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("\(text.components(separatedBy: .newlines).count) lines • \(text.count) characters")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 12)

                        Text(text)
                            .font(.system(size: 13))
                            .foregroundStyle(.primary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 18)
                            .padding(.bottom, 16)
                    }
                }
            }
            .frame(maxHeight: .infinity)
        }
        .frame(width: 420, height: 320)
        .background(RoundedRectangle(cornerRadius: 16).fill(.ultraThickMaterial))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.white.opacity(0.1), lineWidth: 1))
        .shadow(color: .black.opacity(0.3), radius: 30, x: 0, y: 10)
    }
}

struct TextExtractorToolView: View {
    @EnvironmentObject var appVM: AppViewModel
    @ObservedObject private var permissions = PermissionService.shared

    private var isEnabled: Bool {
        appVM.tools.first(where: { $0.name == "Text Extractor" })?.isEnabled ?? false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 16) {
                    Image(systemName: "text.viewfinder")
                        .font(.system(size: 28, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(Color.red.gradient, in: RoundedRectangle(cornerRadius: 14))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Text Extractor")
                            .font(.system(size: 24, weight: .bold))
                        Text("Copy text from anywhere on your screen")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { isEnabled },
                        set: { _ in
                            if let tool = appVM.tools.first(where: { $0.name == "Text Extractor" }) {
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

                sectionHeader("OVERVIEW")
                Text("Text Extractor uses Vision OCR on a selected screen region, then copies recognized text automatically.")
                    .font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)

                sectionHeader("REQUIREMENTS")
                Text("Screen Recording permission is required for content outside Craft. Vision OCR runs locally on macOS.")
                    .font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)

                sectionHeader("ACTIVATION")
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Text("Default hotkey:")
                            .font(.system(size: 14))
                        Text("⌥⌘T")
                            .font(.system(size: 14, weight: .semibold, design: .monospaced))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color(nsColor: .quaternaryLabelColor).opacity(0.5), in: RoundedRectangle(cornerRadius: 6))
                    }

                    HStack(spacing: 10) {
                        Button {
                            startTextExtractor()
                        } label: {
                            Label("Start Text Extractor", systemImage: "scope")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(!permissions.hasScreenRecording)

                        if !permissions.hasScreenRecording {
                            Button("Allow Screen Recording") {
                                PermissionService.shared.requestScreenRecordingPrompt()
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding(.top, 10)

                if isEnabled && !permissions.missingGlobalToolPermissions.isEmpty {
                    PermissionWarningView(permissions: permissions.missingGlobalToolPermissions)
                        .padding(.top, 12)
                }

                sectionHeader("HOW TO USE")
                Text("Press the hotkey, drag a rectangle over the text you want, and release. The recognized text is copied to your clipboard automatically. Press Escape to cancel.")
                    .font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)
            }
            .padding(32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear {
            permissions.refresh()
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .bold))
            .foregroundStyle(.secondary)
            .tracking(0.5)
            .padding(.top, 24)
    }

    private func startTextExtractor() {
        if !isEnabled, let tool = appVM.tools.first(where: { $0.name == "Text Extractor" }) {
            appVM.toggle(tool)
        }
        GlobalToolController.shared.startTextExtractor()
    }
}

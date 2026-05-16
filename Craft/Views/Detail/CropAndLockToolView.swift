import SwiftUI
import AppKit

struct CropAndLockToolView: View {
    @EnvironmentObject var appVM: AppViewModel
    @ObservedObject private var permissions = PermissionService.shared

    private var isEnabled: Bool {
        appVM.tools.first(where: { $0.name == "Crop and Lock" })?.isEnabled ?? false
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 16) {
                    Image(systemName: "crop")
                        .font(.system(size: 26, weight: .medium))
                        .foregroundStyle(.white)
                        .frame(width: 60, height: 60)
                        .background(Color.teal.gradient, in: RoundedRectangle(cornerRadius: 14))

                    VStack(alignment: .leading, spacing: 4) {
                        Text("Crop and Lock")
                            .font(.system(size: 24, weight: .bold))
                        Text("Crop any window into a live floating thumbnail")
                            .font(.system(size: 14))
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Toggle("", isOn: Binding(
                        get: { isEnabled },
                        set: { _ in
                            if let tool = appVM.tools.first(where: { $0.name == "Crop and Lock" }) {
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
                Text("Crop any part of any window into a small floating thumbnail that updates live. Perfect for keeping an eye on a chart, a video, terminal output, or a chat — without giving up screen real estate to a whole window.")
                    .font(.system(size: 14))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 10)

                sectionHeader("REQUIREMENTS")
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top, spacing: 12) {
                        Image(systemName: permissions.hasScreenRecording ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(permissions.hasScreenRecording ? .green : .orange)
                            .font(.system(size: 16))
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Screen Recording").font(.system(size: 13, weight: .semibold))
                            Text("Required to capture live content from other windows.")
                                .font(.system(size: 12))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if !permissions.hasScreenRecording {
                            Button("Grant") {
                                PermissionService.shared.requestScreenRecordingPrompt()
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                    }
                }
                .padding(12)
                .background(Color(nsColor: .quaternaryLabelColor).opacity(0.25), in: RoundedRectangle(cornerRadius: 10))
                .padding(.top, 10)

                sectionHeader("ACTIVATION")
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Text("Default hotkey:")
                            .font(.system(size: 14))
                        keyCap("⌘⌃⇧T")
                    }

                    Button {
                        startCropAndLock()
                    } label: {
                        Label("Create Crop Thumbnail", systemImage: "crop")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!permissions.hasScreenRecording)
                }
                .padding(.top, 10)

                sectionHeader("HOW TO USE")
                VStack(alignment: .leading, spacing: 8) {
                    Text("• Press ⌘⌃⇧T to start.")
                    Text("• A window picker appears — select the window to crop.")
                    Text("• Drag to define the region you want to monitor.")
                    Text("• A floating thumbnail appears showing that region live.")
                    Text("• Drag the thumbnail to reposition it anywhere.")
                    Text("• Close the thumbnail when you're done.")
                    Text("• You can have several crop thumbnails open at once.")
                }
                .font(.system(size: 14))
                .padding(.top, 10)
            }
            .padding(32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { permissions.refresh() }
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

    private func startCropAndLock() {
        if !isEnabled, let tool = appVM.tools.first(where: { $0.name == "Crop and Lock" }) {
            appVM.toggle(tool)
        }
        GlobalToolController.shared.startCropAndLock()
    }
}

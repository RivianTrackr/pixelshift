import SwiftUI

/// PixelShift → Settings… (⌘,).
struct SettingsView: View {
    @Bindable var updates: Updates
    @State private var folders: [URL] = []

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        Form {
            Section("Updates") {
                Toggle("Check for updates automatically", isOn: $updates.automaticChecks)
                Toggle("Download and install updates automatically", isOn: $updates.automaticDownloads)
                    .disabled(!updates.automaticChecks)
                LabeledContent("Version", value: version)
                LabeledContent("Last checked") {
                    Text(updates.lastChecked.map { $0.formatted(date: .abbreviated, time: .shortened) } ?? "Never")
                }
                HStack {
                    Spacer()
                    Button("Check Now") { updates.check() }
                        .disabled(!updates.canCheck)
                }
            }

            Section {
                if folders.isEmpty {
                    Text("None")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(folders, id: \.self) { folder in
                        LabeledContent {
                            Button("Forget") {
                                FolderAccess.forget(folder)
                                folders = FolderAccess.folders
                            }
                        } label: {
                            Text(displayPath(folder))
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .help(folder.path)
                        }
                    }
                    HStack {
                        Spacer()
                        Button("Forget All") {
                            FolderAccess.forgetAll()
                            folders = FolderAccess.folders
                        }
                    }
                }
            } header: {
                Text("Folder access")
            } footer: {
                Text("Folders you allowed PixelShift to save into when saving next to the originals. After you forget one, PixelShift asks again the next time it needs it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
        .onAppear {
            updates.refresh()
            folders = FolderAccess.folders
        }
    }

    private func displayPath(_ url: URL) -> String {
        let home = realHomeDirectory()
        return url.path.hasPrefix(home) ? "~" + url.path.dropFirst(home.count) : url.path
    }
}

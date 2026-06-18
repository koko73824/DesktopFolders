import SwiftUI

/// Lazily pre-warmed NSOpenPanel for instant showing.
private let folderPanel: NSOpenPanel = {
    let panel = NSOpenPanel()
    panel.canChooseFiles = false
    panel.canChooseDirectories = true
    panel.allowsMultipleSelection = false
    panel.canCreateDirectories = false
    panel.directoryURL = URL(fileURLWithPath: NSHomeDirectory() + "/Desktop")
    panel.message = "Select a folder to show on Desktop"
    panel.prompt = "Add Folder"
    panel.level = .modalPanel
    // Touch every property once to force full initialization
    _ = panel.canChooseFiles
    _ = panel.canChooseDirectories
    _ = panel.allowsMultipleSelection
    _ = panel.level
    return panel
}()

struct ContentView: View {
    @ObservedObject var store: FolderStore

    var body: some View {
        VStack(spacing: 0) {
            // ── Toggle Section ──
            VStack(spacing: 4) {
                Toggle(isOn: Binding(
                    get: { store.isShowing },
                    set: { _ in store.toggle() }
                )) {
                    HStack(spacing: 8) {
                        Image(systemName: "desktopcomputer")
                            .foregroundStyle(.secondary)
                            .font(.body)
                        Text("Show on Desktop")
                            .font(.body)
                    }
                }
                .toggleStyle(.switch)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)

                HStack(spacing: 4) {
                    Image(systemName: store.isShowing
                          ? "circle.fill" : "circle")
                    .font(.system(size: 7))
                    .foregroundStyle(store.isShowing ? .green : .secondary)
                    Text(store.isShowing
                         ? "\(store.folders.count) folder\(store.folders.count == 1 ? "" : "s") on Desktop"
                         : "Symlinks hidden")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            .padding(.bottom, 6)

            Divider()

            // ── Folder List Section ──
            if store.folders.isEmpty {
                VStack(spacing: 6) {
                    Spacer().frame(height: 8)
                    Image(systemName: "folder.badge.questionmark")
                        .font(.largeTitle)
                        .foregroundStyle(.tertiary)
                    Text("No folders yet")
                        .font(.body)
                        .foregroundStyle(.secondary)
                    Text("Click \"Add Folder\" to pick a folder")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                    Spacer().frame(height: 8)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            } else {
                List {
                    ForEach(store.folders, id: \.self) { path in
                        HStack(spacing: 8) {
                            Image(systemName: "folder")
                                .foregroundStyle(.secondary)
                                .font(.body)

                            Text(displayPath(path))
                                .font(.body)
                                .lineLimit(1)
                                .truncationMode(.middle)

                            Spacer()

                            Button {
                                store.removeFolder(path)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.secondary.opacity(0.4))
                                    .font(.body)
                            }
                            .buttonStyle(.plain)
                            .help("Remove folder")
                        }
                        .padding(.vertical, 2)
                        .listRowSeparator(.hidden)
                        .listRowInsets(EdgeInsets())
                    }
                    .onMove { sources, dest in
                        store.moveFolder(from: sources, to: dest)
                    }
                }
                .listStyle(.plain)
                .frame(minHeight: 120, maxHeight: 200)
            }

            Divider()

            // ── Action Buttons ──
            HStack(spacing: 8) {
                Button {
                    pickFolder()
                } label: {
                    Label("Add Folder", systemImage: "plus")
                        .font(.body)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)

                Button {
                    withAnimation {
                        store.hide()
                        store.folders.removeAll()
                    }
                } label: {
                    Label("Remove All", systemImage: "trash")
                        .font(.body)
                }
                .buttonStyle(.borderless)
                .controlSize(.small)
                .foregroundStyle(.secondary)
                .disabled(store.folders.isEmpty)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)

            // ── Footer ──
            HStack {
                Text("v0.1.0")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)

                Spacer()

                Toggle(isOn: Binding(
                    get: { store.launchAtLogin },
                    set: { _ in store.toggleLaunchAtLogin() }
                )) {
                    Image(systemName: "power")
                        .font(.caption)
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                .help("Launch at Login")

                Button("Quit") {
                    store.hide()
                    NSApplication.shared.terminate(nil)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .background(Color(.windowBackgroundColor).opacity(0.5))
        }
        .frame(width: 300)
    }

    // MARK: - Folder Picker

    /// Opens a native macOS folder picker dialog.
    private func pickFolder() {
        // Dismiss the popover so it doesn't compete with the panel
        if let window = NSApp.keyWindow {
            window.close()
        }

        // Use the pre-warmed panel — appears instantly
        let panel = folderPanel
        panel.center()
        panel.makeKeyAndOrderFront(nil)

        let response = panel.runModal()
        if response == .OK, let url = panel.url {
            store.addFolder(url.path)
        }
    }

    // MARK: - Helpers

    /// Convert an absolute path to a user-friendly `~/…` display.
    private func displayPath(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if path.hasPrefix(home) {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }
}

// MARK: - Preview

#Preview("With Folders") {
    let store = FolderStore()
    store.folders = ["~/Projects", "~/Documents/Work", "~/Downloads"]
    store.isShowing = true
    return ContentView(store: store)
}

#Preview("Empty State") {
    ContentView(store: FolderStore())
}

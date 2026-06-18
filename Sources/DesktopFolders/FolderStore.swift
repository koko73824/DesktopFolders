import Foundation
import AppKit
import Combine
import ServiceManagement

/// Persists the folder list and drives the show/hide logic.
final class FolderStore: ObservableObject {
    @Published var folders: [String] = []
    @Published var isShowing = false
    @Published var launchAtLogin = false

    private let manager = DesktopLinkManager()
    private let saveURL: URL
    private let appDir: URL
    private let fm = FileManager.default
    private let cleanupLabel = "com.desktopfolders.cleanup"
    private let symlinkSuffix = " →"  // must match DesktopLinkManager default

    init() {
        let support = fm.urls(for: .applicationSupportDirectory,
                              in: .userDomainMask).first!
        appDir = support.appendingPathComponent("DesktopFolders")
        try? fm.createDirectory(at: appDir, withIntermediateDirectories: true)
        saveURL = appDir.appendingPathComponent("config.json")
        load()
        // Check current login item status
        launchAtLogin = SMAppService.mainApp.status == .enabled

        // Install a launchd agent that cleans up on next login if the app is gone.
        // This covers the "quit first, then trash" scenario.
        installCleanupAgent()

        // Observe termination for immediate cleanup when app is in Trash.
        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.handleTermination()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Self-Cleanup on Deletion

    /// Installs a launchd agent that removes config + login item on next login
    /// if the app bundle is no longer at its current path.
    /// Paths are passed via base64 to avoid shell injection from unusual bundle paths.
    private func installCleanupAgent() {
        let scriptURL = appDir.appendingPathComponent("cleanup.sh")
        let launchAgentsDir = fm.urls(for: .libraryDirectory, in: .userDomainMask).first!
            .appendingPathComponent("LaunchAgents")
        let plistURL = launchAgentsDir.appendingPathComponent("\(cleanupLabel).plist")
        let appPath = Bundle.main.bundlePath
        let configDir = appDir.path

        // Encode paths in base64 to prevent shell injection from unusual characters
        let appPathB64 = appPath.data(using: .utf8)!.base64EncodedString()
        let configDirB64 = configDir.data(using: .utf8)!.base64EncodedString()
        let plistPathB64 = plistURL.path.data(using: .utf8)!.base64EncodedString()

        // 1. Write cleanup script with paths encoded in base64
        let script = """
        #!/bin/bash
        set -euo pipefail
        app_path=$(echo "\(appPathB64)" | base64 -d)
        config_dir=$(echo "\(configDirB64)" | base64 -d)
        plist_path=$(echo "\(plistPathB64)" | base64 -d)

        # Safety: refuse to operate on empty or root paths
        for p in "$app_path" "$config_dir" "$plist_path"; do
            if [ -z "$p" ] || [ "$p" = "/" ]; then
                exit 1
            fi
        done

        if [ ! -d "$app_path" ]; then
            # Remove login item
            /usr/bin/osascript -e 'tell application "System Events" to delete every login item whose name is "DesktopFolders"' 2>/dev/null || true
            # Unload launchd agent, remove its plist
            /bin/launchctl bootout gui/$(id -u) "$plist_path" 2>/dev/null || true
            rm -f "$plist_path"
            # Remove config + script
            rm -rf "$config_dir"
            # Remove Preferences plist (auto-created by macOS NSOpenPanel)
            rm -f "$HOME/Library/Preferences/com.desktopfolders.app.plist"
            # Remove Saved Application State (auto-created by macOS)
            rm -rf "$HOME/Library/Saved Application State/com.desktopfolders.app.savedState"
            # Remove Desktop marker and symlinks
            rm -f "$HOME/Desktop/.desktop-folders-active"
            find "$HOME/Desktop" -maxdepth 1 -type l -name '*\(symlinkSuffix)' -delete 2>/dev/null || true
        fi
        """
        try? script.write(to: scriptURL, atomically: true, encoding: .utf8)
        try? fm.setAttributes([.posixPermissions: 0o755],
                              ofItemAtPath: scriptURL.path)

        // 2. Write launchd plist
        let plist: [String: Any] = [
            "Label": cleanupLabel,
            "ProgramArguments": ["/bin/bash", scriptURL.path],
            "RunAtLoad": true,
            "KeepAlive": false,
        ]
        try? fm.createDirectory(at: launchAgentsDir, withIntermediateDirectories: true)
        if let data = try? PropertyListSerialization.data(
            fromPropertyList: plist, format: .xml, options: 0
        ) {
            try? data.write(to: plistURL)
        }

        // 3. Unload any stale agent, then load fresh
        let unload = Process()
        unload.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        unload.arguments = ["bootout", "gui/\(getuid())", plistURL.path]
        try? unload.run()
        unload.waitUntilExit()

        let load = Process()
        load.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        load.arguments = ["load", plistURL.path]
        try? load.run()
    }

    /// Removes the launchd agent plist and script (used during trash cleanup).
    private func removeCleanupAgent() {
        let launchAgentsDir = fm.urls(for: .libraryDirectory, in: .userDomainMask).first!
            .appendingPathComponent("LaunchAgents")
        let plistURL = launchAgentsDir.appendingPathComponent("\(cleanupLabel).plist")
        let scriptURL = appDir.appendingPathComponent("cleanup.sh")

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        proc.arguments = ["bootout", "gui/\(getuid())", plistURL.path]
        try? proc.run()
        proc.waitUntilExit()

        try? fm.removeItem(at: plistURL)
        try? fm.removeItem(at: scriptURL)
    }

    /// Full cleanup: removes ALL files created by the app — config, login item,
    /// launchd agent, prefs plist, saved state, and Desktop symlinks.
    private func performCleanup() {
        let home = fm.homeDirectoryForCurrentUser

        // 1. Login item
        if SMAppService.mainApp.status == .enabled {
            try? SMAppService.mainApp.unregister()
        }

        // 2. Launchd agent (plist + script)
        removeCleanupAgent()

        // 3. Config directory
        try? fm.removeItem(at: appDir)

        // 4. Preferences — macOS auto-creates this for NSOpenPanel
        let prefs = home.appendingPathComponent("Library/Preferences/com.desktopfolders.app.plist")
        try? fm.removeItem(at: prefs)

        // 5. Saved Application State — macOS auto-creates this
        let savedState = home.appendingPathComponent("Library/Saved Application State/com.desktopfolders.app.savedState")
        try? fm.removeItem(at: savedState)

        // 6. Desktop symlinks + marker file
        let desktop = home.appendingPathComponent("Desktop")
        let marker = desktop.appendingPathComponent(".desktop-folders-active")
        try? fm.removeItem(at: marker)
        // Remove any symlink ending with " →" on Desktop
        if let items = try? fm.contentsOfDirectory(at: desktop,
                includingPropertiesForKeys: [.isSymbolicLinkKey]) {
            for item in items where item.lastPathComponent.hasSuffix(symlinkSuffix) {
                try? fm.removeItem(at: item)
            }
        }
    }

    /// Called when the app is about to terminate.
    private func handleTermination() {
        let bundlePath = Bundle.main.bundlePath
        if bundlePath.contains(".Trash") || bundlePath.contains("/Trash/") {
            performCleanup()
        }
        // If NOT in Trash, the launchd agent stays installed to protect
        // against future deletion while the app isn't running.
    }

    // MARK: - Login Item

    func toggleLaunchAtLogin() {
        launchAtLogin.toggle()
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("Failed to update login item: \(error)")
            launchAtLogin.toggle() // revert on failure
        }
    }

    // MARK: - Public API

    func toggle() {
        if isShowing {
            hide()
        } else {
            show()
        }
    }

    func show() {
        try? manager.show(folders: folders)
        isShowing = manager.isShowing
    }

    func hide() {
        manager.hide(folders: folders)
        isShowing = false
    }

    func addFolder(_ path: String) {
        let normalized = (path as NSString).standardizingPath
        guard !normalized.isEmpty,
              !folders.contains(normalized) else { return }

        // Resolve symlinks to verify the real path is a directory
        let resolved: String
        if let dest = try? fm.destinationOfSymbolicLink(atPath: normalized) {
            resolved = (dest as NSString).standardizingPath
        } else {
            resolved = normalized
        }

        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: resolved, isDirectory: &isDir),
              isDir.boolValue else { return }

        do {
            try manager.show(folders: [normalized])
            isShowing = manager.isShowing
        } catch {
            // Unable to create symlink — don't add to list
            return
        }

        folders.append(normalized)
        save()
    }

    /// Move a folder from one index to another (drag reorder), then persist.
    func moveFolder(from offsets: IndexSet, to destination: Int) {
        folders.move(fromOffsets: offsets, toOffset: destination)
        save()
    }

    func removeFolder(_ path: String) {
        folders.removeAll { $0 == path }
        manager.hide(folders: [path])
        if folders.isEmpty {
            isShowing = false
        }
        save()
    }

    // MARK: - Persistence

    private func save() {
        guard let data = try? JSONEncoder().encode(folders) else { return }
        try? data.write(to: saveURL, options: .atomic)
    }

    private func load() {
        guard let data = try? Data(contentsOf: saveURL),
              let decoded = try? JSONDecoder().decode([String].self, from: data)
        else { return }
        folders = decoded
        isShowing = manager.isShowing
    }
}

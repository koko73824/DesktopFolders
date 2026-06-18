import Foundation
import SwiftUI

/// Core engine: creates/removes symlinks on the user's Desktop.
final class DesktopLinkManager {
    private let fm = FileManager.default
    private let desktop: URL
    private let markerFileName = ".desktop-folders-active"
    private let suffix: String

    init(suffix: String = " →") {
        self.suffix = suffix
        self.desktop = fm.homeDirectoryForCurrentUser
            .appendingPathComponent("Desktop")
    }

    // MARK: - Status

    /// Whether the symlinks are currently shown on Desktop.
    var isShowing: Bool {
        fm.fileExists(atPath: desktop.appendingPathComponent(markerFileName).path)
    }

    // MARK: - Show / Hide

    /// Create symlinks for the given folder paths on the Desktop.
    /// Tries each folder independently so one failure doesn't block the rest.
    /// Throws only if the marker file cannot be written.
    func show(folders: [String]) throws {
        guard !folders.isEmpty else { return }

        // Write marker file so we know they're active
        try "".write(to: desktop.appendingPathComponent(markerFileName),
                     atomically: true, encoding: .utf8)

        for path in folders {
            let expanded = (path as NSString).expandingTildeInPath
            let src = URL(fileURLWithPath: expanded)
            guard fm.isReadableFile(atPath: src.path) else { continue }

            let linkName = src.lastPathComponent + suffix
            let dst = desktop.appendingPathComponent(linkName)

            // Remove stale link if present
            try? fm.removeItem(at: dst)
            // Individual symlink failures are non-fatal (e.g. permissions changed)
            try? fm.createSymbolicLink(at: dst, withDestinationURL: src)
        }
    }

    /// Remove all symlinks from the Desktop.
    func hide(folders: [String]) {
        try? fm.removeItem(at: desktop.appendingPathComponent(markerFileName))
        for path in folders {
            let expanded = (path as NSString).expandingTildeInPath
            let src = URL(fileURLWithPath: expanded)
            let linkName = src.lastPathComponent + suffix
            let dst = desktop.appendingPathComponent(linkName)
            try? fm.removeItem(at: dst)
        }
    }
}

import SwiftUI

@main
struct DesktopFoldersApp: App {
    @StateObject private var store = FolderStore()

    var body: some Scene {
        MenuBarExtra {
            ContentView(store: store)
        } label: {
            // Menubar icon changes when symlinks are active
            Image(systemName: store.isShowing ? "folder.fill" : "folder")
        }
        .menuBarExtraStyle(.window)
    }
}

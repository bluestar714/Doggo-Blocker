import SwiftUI
import AppKit

@main
struct DoggoBlockerApp: App {
    init() {
        // メニューを開く前から犬が出現するよう、起動時にタイマーを開始する
        DoggoManager.shared.start()
        PackStore.shared.start()
    }

    var body: some Scene {
        MenuBarExtra("Doggo Blocker", systemImage: "pawprint.fill") {
            MenuContent()
        }

        Window("設定", id: SettingsView.windowID) {
            SettingsView()
        }
        .windowResizability(.contentSize)
        .handlesExternalEvents(matching: ["settings"])
    }
}

private struct MenuContent: View {
    @ObservedObject private var manager = DoggoManager.shared
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text(manager.statusText)
        Divider()
        Button("設定") {
            openWindow(id: SettingsView.windowID)
            NSApp.activate(ignoringOtherApps: true)
        }
        Divider()
        Button(manager.isPaused ? "再開" : "一時停止") {
            manager.isPaused.toggle()
        }
        Divider()
        Button("終了") {
            NSApplication.shared.terminate(nil)
        }
    }
}

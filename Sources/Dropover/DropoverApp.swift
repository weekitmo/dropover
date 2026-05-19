import SwiftUI
import AppKit

@main
struct DropoverApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        MenuBarExtra {
            Button("Show/Hide Window") {
                appDelegate.windowController.toggle(appState: appDelegate.appState)
            }
            .keyboardShortcut("d", modifiers: [.command, .shift])

            Divider()

            Button("Clear All Items") {
                appDelegate.appState.removeAll()
            }

            Divider()

            Button("Quit Dropover") {
                appDelegate.appState.save()
                NSApplication.shared.terminate(nil)
            }
        } label: {
            Image(systemName: "tray.and.arrow.down.fill")
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let windowController = DropoverWindowController()
    let appState = AppState()
    private let hotkeyManager = GlobalHotkeyManager()

    func applicationDidFinishLaunching(_ notification: Notification) {
        appState.themeMode.apply()
        hotkeyManager.register()

        NotificationCenter.default.addObserver(
            forName: GlobalHotkeyManager.toggleNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.windowController.toggle(appState: self.appState)
        }

        NSApp.setActivationPolicy(.accessory)
        windowController.show(appState: appState)
        appState.isWindowVisible = true
    }

    func applicationWillTerminate(_ notification: Notification) {
        appState.save()
        hotkeyManager.unregister()
    }
}

import SwiftUI

@main
struct CopyPathApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        Window("Copy Path", id: "main") {
            ContentView()
        }
        .windowResizability(.contentSize)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let launchedAt = Date()

    /// A menu bar icon is the whole point of staying alive without a window.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        !StatusItemController.shared.keepsAppRunningWithoutWindows && !PathViewerController.shared.isShowing
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        StatusItemController.shared.apply(isVisible: SharedSettings.shared.load().showsStatusItem)
        HotKeyCenter.shared.onTrigger = { PathActions.perform($0) }
        HotKeyCenter.shared.apply(SharedSettings.shared.loadHotKeys())
        ToastCenter.shared.observeExtensionCopies()
        NSApp.activate(ignoringOtherApps: true)

        for name in [NSWindow.willCloseNotification, NSWindow.didBecomeKeyNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated {
                    // Let the window finish closing before counting windows.
                    DispatchQueue.main.async { StatusItemController.shared.updateActivationPolicy() }
                }
            }
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        StatusItemController.shared.updateActivationPolicy()
        return true
    }

    /// The Finder extension opens `copypath://view?…` to put the View Path
    /// panel on screen.
    func application(_ application: NSApplication, open urls: [URL]) {
        guard let request = urls.lazy.compactMap(PathViewerRequest.init(url:)).first else { return }
        PathViewerController.shared.show(request)

        // Launching for the panel also opens the settings window, which nobody
        // asked for. Close it, but only when this launch is what opened it.
        if Date().timeIntervalSince(launchedAt) < 3 {
            settingsWindow?.close()
        }
    }

    private var settingsWindow: NSWindow? {
        NSApp.windows.first { $0.title == "Copy Path" && $0.isVisible }
    }
}

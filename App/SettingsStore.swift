import AppKit
import FinderSync
import Observation

@MainActor
@Observable
final class SettingsStore {
    /// Persisted to the shared domain on every change so the extension picks it
    /// up on its next menu click — no relaunch of Finder required.
    var options: PathOptions {
        didSet {
            guard options != oldValue else { return }
            SharedSettings.shared.save(options)
        }
    }

    /// The rows Finder shows, in order. Saved on every edit for the same reason
    /// as `options`.
    var entries: [MenuEntry] {
        didSet {
            guard entries != oldValue else { return }
            SharedSettings.shared.save(menu: entries)
        }
    }

    /// Global shortcuts. Re-registered as they change so a new combination
    /// works without a relaunch.
    var hotKeys: [HotKeyBinding] {
        didSet {
            guard hotKeys != oldValue else { return }
            SharedSettings.shared.save(hotKeys: hotKeys)
            HotKeyCenter.shared.apply(hotKeys)
        }
    }

    private(set) var isExtensionEnabled: Bool

    init() {
        options = SharedSettings.shared.load()
        entries = SharedSettings.shared.loadMenu()
        hotKeys = SharedSettings.shared.loadHotKeys()
        isExtensionEnabled = FIFinderSyncController.isExtensionEnabled
    }

    func refreshExtensionStatus() {
        isExtensionEnabled = FIFinderSyncController.isExtensionEnabled
    }

    func openExtensionSettings() { Self.openExtensionSettings() }

    static func openExtensionSettings() {
        let panes = [
            "x-apple.systempreferences:com.apple.LoginItems-Settings.extension",
            "x-apple.systempreferences:com.apple.ExtensionsPreferences",
        ]
        for pane in panes {
            if let url = URL(string: pane), NSWorkspace.shared.open(url) { return }
        }
        FIFinderSyncController.showExtensionManagementInterface()
    }
}

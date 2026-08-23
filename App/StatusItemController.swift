import AppKit

/// The optional menu bar icon. Off by default: the app is a settings window and
/// a Finder extension, and neither needs to sit in the menu bar.
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    static let shared = StatusItemController()

    /// Set by the settings window so the menu can bring it back after it closes.
    var openSettings: (() -> Void)?

    private var statusItem: NSStatusItem?
    private var isEnabled = false

    func apply(isVisible: Bool) {
        isEnabled = isVisible
        if isVisible {
            if statusItem == nil { statusItem = makeStatusItem() }
        } else {
            statusItem.map(NSStatusBar.system.removeStatusItem)
            statusItem = nil
        }
        updateActivationPolicy()
    }

    /// With the menu bar icon on, the app outlives its windows — so drop the
    /// Dock icon while none are showing, and take it back (with the app menu)
    /// when one opens.
    func updateActivationPolicy() {
        let hasWindow = NSApp.windows.contains { $0.isVisible && $0.canBecomeMain }
        NSApp.setActivationPolicy(isEnabled && !hasWindow ? .accessory : .regular)
    }

    var keepsAppRunningWithoutWindows: Bool { isEnabled }

    private func makeStatusItem() -> NSStatusItem {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let icon = NSImage(systemSymbolName: MenuEntry.symbolName, accessibilityDescription: "Copy Path")
        icon?.isTemplate = true
        item.button?.image = icon
        item.button?.toolTip = "Copy Path"

        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        return item
    }

    // MARK: - Menu

    /// Rebuilt on every open: the actions carry whatever shortcuts are bound
    /// right now.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        let hotKeys = SharedSettings.shared.loadHotKeys()
        for action in HotKeyBinding.Action.allCases {
            let item = NSMenuItem(
                title: action == .viewPath ? "\(action.title)…" : action.title,
                action: #selector(runAction(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = action.rawValue
            if let binding = hotKeys.first(where: { $0.action == action }), binding.isAssigned {
                let shortcut = binding.menuKeyEquivalent
                item.keyEquivalent = shortcut.key
                item.keyEquivalentModifierMask = shortcut.modifiers
            }
            menu.addItem(item)
        }

        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(showSettings), keyEquivalent: ",")
            .target = self
        menu.addItem(withTitle: "Finder Extension Settings…", action: #selector(showExtensionSettings), keyEquivalent: "")
            .target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Copy Path", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    // MARK: - Actions

    /// The same work the shortcuts do, on whatever Finder has selected.
    @objc private func runAction(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let action = HotKeyBinding.Action(rawValue: raw)
        else { return }
        PathActions.perform(action)
    }

    @objc private func showSettings() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.title == "Copy Path" && $0.canBecomeMain }) {
            window.makeKeyAndOrderFront(nil)
        } else {
            openSettings?()
        }
    }

    @objc private func showExtensionSettings() {
        SettingsStore.openExtensionSettings()
    }
}

import AppKit
import FinderSync
import os

/// Adds the configured copy-path rows to Finder's own right-click menu.
final class FinderSync: FIFinderSync {
    private let logger = Logger(subsystem: "com.schachte.CopyPath", category: "FinderSync")

    override init() {
        super.init()
        // Everything: Finder only offers menus for directories the extension
        // observes, and the user can right-click anywhere.
        FIFinderSyncController.default().directoryURLs = [URL(fileURLWithPath: "/")]
    }

    // MARK: - Menu

    override func menu(for menuKind: FIMenuKind) -> NSMenu {
        let menu = NSMenu(title: "")
        switch menuKind {
        case .contextualMenuForItems, .contextualMenuForContainer, .contextualMenuForSidebar:
            break
        default:
            return menu
        }

        let entries = SharedSettings.shared.loadMenu()
        guard !entries.isEmpty else { return menu }

        let options = SharedSettings.shared.load()
        let suffix = countSuffix(for: targetURLs().count)
        // Read fresh so a shortcut changed in the app shows up on this click.
        let hotKeys = SharedSettings.shared.loadHotKeys()
        let titles = entries.map { title(for: $0, suffix: suffix, hotKeys: hotKeys) }
        let icons = MenuStyle.icons(for: entries.map(\.action))

        // Rules above and below keep the group from blending into whatever
        // Finder and other extensions put around it.
        if options.showsMenuSeparators { menu.addItem(MenuStyle.rule(spanning: titles)) }
        for (entry, title) in zip(entries, titles) {
            menu.addItem(item(for: entry, title: title, icon: icons[entry.action.symbolName]))
        }
        if options.showsMenuSeparators { menu.addItem(MenuStyle.rule(spanning: titles)) }
        return menu
    }

    /// No `target`: it cannot be encoded across to Finder, and setting one
    /// stops the action reaching this object at all.
    private func item(for entry: MenuEntry, title: String, icon: NSImage?) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: selector(for: entry.action), keyEquivalent: "")
        item.image = icon
        return item
    }

    /// Finder drops the key equivalents we set, the same way it drops
    /// separators, so the shortcut rides along in the title instead.
    private func title(for entry: MenuEntry, suffix: String, hotKeys: [HotKeyBinding]) -> String {
        let title = entry.title + suffix
        guard let action = entry.action.hotKeyAction,
              let binding = hotKeys.first(where: { $0.action == action }),
              binding.isAssigned
        else { return title }
        return "\(title)   \(binding.display)"
    }

    private func selector(for action: MenuEntry.Action) -> Selector {
        switch action {
        case .fileAbsolute: return #selector(copyFileAbsolutePath(_:))
        case .fileRelative: return #selector(copyFileRelativePath(_:))
        case .folderAbsolute: return #selector(copyFolderAbsolutePath(_:))
        case .folderRelative: return #selector(copyFolderRelativePath(_:))
        case .parentAbsolute: return #selector(copyParentAbsolutePath(_:))
        case .parentRelative: return #selector(copyParentRelativePath(_:))
        case .viewPath: return #selector(viewPath(_:))
        }
    }

    private func countSuffix(for count: Int) -> String {
        count > 1 ? " (\(count) Items)" : ""
    }

    // MARK: - Actions

    @IBAction func copyFileAbsolutePath(_ sender: AnyObject?) { copy(.item, .absolute) }
    @IBAction func copyFileRelativePath(_ sender: AnyObject?) { copy(.item, .relative) }
    @IBAction func copyFolderAbsolutePath(_ sender: AnyObject?) { copy(.folder, .absolute) }
    @IBAction func copyFolderRelativePath(_ sender: AnyObject?) { copy(.folder, .relative) }
    @IBAction func copyParentAbsolutePath(_ sender: AnyObject?) { copy(.parent, .absolute) }
    @IBAction func copyParentRelativePath(_ sender: AnyObject?) { copy(.parent, .relative) }

    /// The panel belongs to the container app: an extension has no window of
    /// its own, and the app already knows how to format every variant.
    @IBAction func viewPath(_ sender: AnyObject?) {
        let urls = targetURLs()
        guard !urls.isEmpty, let url = PathViewerRequest(urls: urls, base: enclosingFolder()).url else { return }
        NSWorkspace.shared.open(url)
    }

    private func copy(_ target: PathTarget, _ form: PathForm) {
        let urls = targetURLs()
        logger.info("copy \(target.rawValue, privacy: .public)/\(form.rawValue, privacy: .public) for \(urls.count, privacy: .public) item(s)")
        guard !urls.isEmpty else {
            logger.error("Nothing to copy: Finder reported no selection and no targeted URL")
            return
        }
        copy(PathFormatter.text(
            for: target,
            form: form,
            urls: urls,
            enclosingFolder: enclosingFolder(),
            options: SharedSettings.shared.load()
        ))
    }

    // MARK: - Helpers

    private func enclosingFolder() -> URL? {
        FIFinderSyncController.default().targetedURL()
    }

    /// The selection, or the folder the window is showing when the click landed
    /// on empty space.
    private func targetURLs() -> [URL] {
        let controller = FIFinderSyncController.default()
        if let selected = controller.selectedItemURLs(), !selected.isEmpty { return selected }
        if let targeted = controller.targetedURL() { return [targeted] }
        return []
    }

    private func copy(_ text: String) {
        guard !text.isEmpty else {
            logger.error("Formatter produced no text")
            return
        }
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        guard pasteboard.setString(text, forType: .string) else {
            logger.error("Failed to write \(text.count, privacy: .public) characters to the pasteboard")
            return
        }
        logger.info("Copied \(text.count, privacy: .public) characters")
        announce(text)
    }

    /// Best effort: the app shows the toast, and only if it happens to be
    /// running. An extension cannot put anything on screen itself.
    private func announce(_ text: String) {
        guard SharedSettings.shared.load().showsToast else { return }
        DistributedNotificationCenter.default().postNotificationName(
            Notification.Name("com.schachte.CopyPath.didCopy"),
            object: text.components(separatedBy: .newlines).first,
            userInfo: nil,
            deliverImmediately: true
        )
    }
}

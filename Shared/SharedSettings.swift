import Foundation

/// Preferences shared between the container app (writer) and the Finder
/// extension (reader).
///
/// The extension is sandboxed, so it reaches this domain through the
/// `shared-preference` entitlement rather than its own container. CFPreferences
/// is used directly on both sides because `cfprefsd` keeps the two processes in
/// sync, which matters when a setting changes while Finder already has the
/// extension loaded.
struct SharedSettings {
    static let defaultDomain = "com.schachte.CopyPath.shared"
    static let shared = SharedSettings()

    let domain: String

    init(domain: String = SharedSettings.defaultDomain) {
        self.domain = domain
    }

    private var suite: CFString { domain as CFString }

    private enum Key: String, CaseIterable {
        case relativeBase
        case abbreviateHome
        case quoteWhenNeeded
        case separator
        case menuEntries
        case showsMenuSeparators
        case showsStatusItem
        case showsToast
        case hotKeys
    }

    func load() -> PathOptions {
        CFPreferencesAppSynchronize(suite)
        var options = PathOptions()
        if let raw = value(for: .relativeBase) as? String, let base = RelativeBase(rawValue: raw) {
            options.relativeBase = base
        }
        if let flag = value(for: .abbreviateHome) as? Bool {
            options.abbreviateHome = flag
        }
        if let flag = value(for: .quoteWhenNeeded) as? Bool {
            options.quoteWhenNeeded = flag
        }
        if let raw = value(for: .separator) as? String, let separator = PathSeparator(rawValue: raw) {
            options.separator = separator
        }
        if let flag = value(for: .showsMenuSeparators) as? Bool {
            options.showsMenuSeparators = flag
        }
        if let flag = value(for: .showsStatusItem) as? Bool {
            options.showsStatusItem = flag
        }
        if let flag = value(for: .showsToast) as? Bool {
            options.showsToast = flag
        }
        return options
    }

    func save(_ options: PathOptions) {
        set(options.relativeBase.rawValue as NSString, for: .relativeBase)
        set(NSNumber(value: options.abbreviateHome), for: .abbreviateHome)
        set(NSNumber(value: options.quoteWhenNeeded), for: .quoteWhenNeeded)
        set(options.separator.rawValue as NSString, for: .separator)
        set(NSNumber(value: options.showsMenuSeparators), for: .showsMenuSeparators)
        set(NSNumber(value: options.showsStatusItem), for: .showsStatusItem)
        set(NSNumber(value: options.showsToast), for: .showsToast)
        CFPreferencesAppSynchronize(suite)
    }

    /// Falls back to the stock two items whenever nothing has been stored or the
    /// stored list cannot be read; an empty list, on the other hand, is a
    /// deliberate "no items" and is honoured.
    func loadMenu() -> [MenuEntry] {
        CFPreferencesAppSynchronize(suite)
        guard let json = value(for: .menuEntries) as? String,
              let data = json.data(using: .utf8),
              let entries = try? JSONDecoder().decode([MenuEntry].self, from: data)
        else { return MenuEntry.defaults }
        return entries
    }

    func save(menu entries: [MenuEntry]) {
        guard let data = try? JSONEncoder().encode(entries),
              let json = String(data: data, encoding: .utf8)
        else { return }
        set(json as NSString, for: .menuEntries)
        CFPreferencesAppSynchronize(suite)
    }

    /// Every action always has a row, assigned or not, so the settings list is
    /// stable no matter what has been stored.
    func loadHotKeys() -> [HotKeyBinding] {
        CFPreferencesAppSynchronize(suite)
        let stored: [HotKeyBinding]
        if let json = value(for: .hotKeys) as? String,
           let data = json.data(using: .utf8),
           let decoded = try? JSONDecoder().decode([HotKeyBinding].self, from: data) {
            stored = decoded
        } else {
            stored = HotKeyBinding.defaults
        }
        return HotKeyBinding.Action.allCases.map { action in
            stored.first { $0.action == action }
                ?? HotKeyBinding.defaults.first { $0.action == action }
                ?? .unassigned(action)
        }
    }

    func save(hotKeys: [HotKeyBinding]) {
        guard let data = try? JSONEncoder().encode(hotKeys),
              let json = String(data: data, encoding: .utf8)
        else { return }
        set(json as NSString, for: .hotKeys)
        CFPreferencesAppSynchronize(suite)
    }

    func reset() {
        for key in Key.allCases { set(nil, for: key) }
        CFPreferencesAppSynchronize(suite)
    }

    private func value(for key: Key) -> Any? {
        CFPreferencesCopyAppValue(key.rawValue as CFString, suite)
    }

    private func set(_ value: CFPropertyList?, for key: Key) {
        CFPreferencesSetAppValue(key.rawValue as CFString, value, suite)
    }
}

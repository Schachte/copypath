import Foundation

/// Which path an action talks about, relative to the item Finder handed over.
enum PathTarget: String, Codable, CaseIterable, Identifiable {
    /// The selected file or folder.
    case item
    /// The folder holding it — or the item itself, when the item is a folder.
    case folder
    /// One level above that folder.
    case parent

    var id: String { rawValue }

    var title: String {
        switch self {
        case .item: return "File"
        case .folder: return "Current folder"
        case .parent: return "Parent folder"
        }
    }

    var shortTitle: String {
        switch self {
        case .item: return "File"
        case .folder: return "Folder"
        case .parent: return "Parent"
        }
    }
}

/// Whole path, or measured from a base.
enum PathForm: String, Codable, CaseIterable, Identifiable {
    case absolute
    case relative

    var id: String { rawValue }

    var title: String {
        switch self {
        case .absolute: return "Absolute"
        case .relative: return "Relative"
        }
    }
}

/// One row the extension contributes to Finder's context menu.
///
/// The app owns the list — enable, reorder, rename, remove — and the extension
/// renders whatever it finds, so both sides agree on shape but only one side
/// edits.
struct MenuEntry: Codable, Identifiable, Equatable {
    enum Action: String, Codable, CaseIterable, Identifiable {
        case fileAbsolute
        case fileRelative
        case folderAbsolute
        case folderRelative
        case parentAbsolute
        case parentRelative
        /// Opens the panel that shows every path at once.
        case viewPath

        var id: String { rawValue }

        var target: PathTarget? {
            switch self {
            case .fileAbsolute, .fileRelative: return .item
            case .folderAbsolute, .folderRelative: return .folder
            case .parentAbsolute, .parentRelative: return .parent
            case .viewPath: return nil
            }
        }

        var form: PathForm? {
            switch self {
            case .fileAbsolute, .folderAbsolute, .parentAbsolute: return .absolute
            case .fileRelative, .folderRelative, .parentRelative: return .relative
            case .viewPath: return nil
            }
        }

        static func copying(_ target: PathTarget, _ form: PathForm) -> Action {
            switch (target, form) {
            case (.item, .absolute): return .fileAbsolute
            case (.item, .relative): return .fileRelative
            case (.folder, .absolute): return .folderAbsolute
            case (.folder, .relative): return .folderRelative
            case (.parent, .absolute): return .parentAbsolute
            case (.parent, .relative): return .parentRelative
            }
        }

        var defaultTitle: String {
            guard let target, let form else { return "View Path…" }
            switch target {
            case .item: return "Copy \(form.title) Path"
            case .folder, .parent: return "Copy \(form.title) \(target.shortTitle) Path"
            }
        }

        /// The shortcut, if this row has one. Folder and parent rows do not.
        var hotKeyAction: HotKeyBinding.Action? {
            switch self {
            case .fileAbsolute: return .copyAbsolute
            case .fileRelative: return .copyRelative
            case .viewPath: return .viewPath
            default: return nil
            }
        }

        var symbolName: String {
            switch self {
            case .viewPath: return "list.bullet.rectangle"
            default: return MenuEntry.symbolName
            }
        }
    }

    var id: UUID
    var action: Action
    var title: String

    init(id: UUID = UUID(), action: Action, title: String? = nil) {
        self.id = id
        self.action = action
        self.title = title ?? action.defaultTitle
    }

    /// The file's own two paths plus the panel; folder and parent rows are
    /// opt-in from the app.
    static let defaults: [MenuEntry] = [
        MenuEntry(action: .fileAbsolute),
        MenuEntry(action: .fileRelative),
        MenuEntry(action: .viewPath),
    ]

    /// The same glyph in the app's preview and in Finder, so the preview does
    /// not lie about what the menu looks like.
    static let symbolName = "doc.on.clipboard"
}

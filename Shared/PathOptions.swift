import Foundation

/// What a "relative path" is measured against.
enum RelativeBase: String, CaseIterable, Identifiable {
    /// Nearest ancestor directory holding a `.git` entry; falls back to the enclosing folder.
    case gitRoot
    /// The folder the Finder window is showing.
    case enclosingFolder
    /// The user's home directory.
    case homeDirectory

    var id: String { rawValue }

    var title: String {
        switch self {
        case .gitRoot: return "Repository root"
        case .enclosingFolder: return "Enclosing folder"
        case .homeDirectory: return "Home folder"
        }
    }

    var detail: String {
        switch self {
        case .gitRoot: return "Nearest ancestor containing .git, like Xcode or VS Code. Falls back to the enclosing folder."
        case .enclosingFolder: return "The folder the Finder window is showing."
        case .homeDirectory: return "Your home folder, without the leading ~/."
        }
    }
}

/// How multiple selected items are joined together.
enum PathSeparator: String, CaseIterable, Identifiable {
    case newline
    case space

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newline: return "One per line"
        case .space: return "Space separated"
        }
    }

    var string: String {
        switch self {
        case .newline: return "\n"
        case .space: return " "
        }
    }
}

/// Everything the app configures and the extension reads, from the shape of the
/// copied text to how the group of rows is drawn.
///
/// Written by the container app, read by the Finder extension, so it has to
/// survive a round trip through `SharedSettings`.
struct PathOptions: Equatable {
    var relativeBase: RelativeBase = .gitRoot
    var abbreviateHome: Bool = false
    var quoteWhenNeeded: Bool = true
    var separator: PathSeparator = .newline
    /// Draw a divider line above and below the group in Finder's menu.
    var showsMenuSeparators: Bool = true
    /// Keep an icon in the macOS menu bar.
    var showsStatusItem: Bool = false
    /// Flash a toast on screen after a copy.
    var showsToast: Bool = true
}

/// Filesystem lookups the formatter needs, injectable so tests and the
/// settings preview do not touch the real disk.
struct DirectoryProbe {
    var isDirectory: (String) -> Bool
    var isRepositoryRoot: (String) -> Bool

    init(
        isDirectory: @escaping (String) -> Bool = { _ in false },
        isRepositoryRoot: @escaping (String) -> Bool
    ) {
        self.isDirectory = isDirectory
        self.isRepositoryRoot = isRepositoryRoot
    }

    static let live = DirectoryProbe { path in
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory)
        return exists && isDirectory.boolValue
    } isRepositoryRoot: { path in
        FileManager.default.fileExists(atPath: (path as NSString).appendingPathComponent(".git"))
    }
}

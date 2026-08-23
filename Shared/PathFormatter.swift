import Foundation

/// Turns the URLs Finder hands us into the text we put on the pasteboard.
enum PathFormatter {
    // MARK: - Pasteboard text

    static func absoluteText(
        for urls: [URL],
        options: PathOptions,
        home: String = NSHomeDirectory()
    ) -> String {
        joined(urls.map { absolutePath(for: $0, options: options, home: home) }, options: options)
    }

    static func relativeText(
        for urls: [URL],
        enclosingFolder: URL?,
        options: PathOptions,
        home: String = NSHomeDirectory(),
        probe: DirectoryProbe = .live
    ) -> String {
        let paths = urls.map { url -> String in
            let base = base(for: url, enclosingFolder: enclosingFolder, options: options, home: home, probe: probe)
            guard let relative = relativePath(of: url, from: base) else {
                // Item lives outside the base — an absolute path beats a pile of "..".
                return absolutePath(for: url, options: options, home: home)
            }
            return relative
        }
        return joined(paths, options: options)
    }

    /// One entry point for every menu action: pick the path the action talks
    /// about, then render it.
    static func text(
        for target: PathTarget,
        form: PathForm,
        urls: [URL],
        enclosingFolder: URL?,
        options: PathOptions,
        home: String = NSHomeDirectory(),
        probe: DirectoryProbe = .live
    ) -> String {
        // Three files in one folder share one folder path — copy it once.
        let resolved = deduplicated(urls.map { url(for: target, from: $0, probe: probe) })
        switch form {
        case .absolute:
            return absoluteText(for: resolved, options: options, home: home)
        case .relative:
            return relativeText(for: resolved, enclosingFolder: enclosingFolder, options: options, home: home, probe: probe)
        }
    }

    static func url(for target: PathTarget, from url: URL, probe: DirectoryProbe = .live) -> URL {
        switch target {
        case .item: return url
        case .folder: return folder(of: url, probe: probe)
        case .parent: return folder(of: url, probe: probe).deletingLastPathComponent()
        }
    }

    private static func folder(of url: URL, probe: DirectoryProbe) -> URL {
        probe.isDirectory(standardized(url)) ? url : url.deletingLastPathComponent()
    }

    private static func deduplicated(_ urls: [URL]) -> [URL] {
        var seen = Set<String>()
        return urls.filter { seen.insert(standardized($0)).inserted }
    }

    private static func joined(_ paths: [String], options: PathOptions) -> String {
        paths.map { options.quoteWhenNeeded ? shellQuoted($0) : $0 }
            .joined(separator: options.separator.string)
    }

    // MARK: - Path building

    static func absolutePath(for url: URL, options: PathOptions, home: String = NSHomeDirectory()) -> String {
        let path = standardized(url)
        guard options.abbreviateHome else { return path }
        if path == home { return "~" }
        guard path.hasPrefix(home + "/") else { return path }
        return "~" + path.dropFirst(home.count)
    }

    /// Nearest ancestor holding a `.git` entry, searched from the item's
    /// enclosing folder upwards. Starting at the parent rather than the item
    /// means a repository folder itself resolves to its own name rather than ".".
    static func repositoryRoot(for url: URL, probe: DirectoryProbe = .live) -> String? {
        var components = (standardized(url) as NSString).pathComponents
        guard components.count > 1 else { return nil }
        components.removeLast()
        while components.count > 1 {
            let path = NSString.path(withComponents: components)
            if probe.isRepositoryRoot(path) { return path }
            components.removeLast()
        }
        return nil
    }

    private static func base(
        for url: URL,
        enclosingFolder: URL?,
        options: PathOptions,
        home: String,
        probe: DirectoryProbe
    ) -> String {
        switch options.relativeBase {
        case .homeDirectory:
            return home
        case .enclosingFolder:
            return enclosing(of: url, enclosingFolder: enclosingFolder)
        case .gitRoot:
            return repositoryRoot(for: url, probe: probe) ?? enclosing(of: url, enclosingFolder: enclosingFolder)
        }
    }

    /// The folder a path should be read as living in. Right-clicking a window's
    /// background targets the folder itself, so step up to its parent to keep
    /// the folder's own name in the result.
    private static func enclosing(of url: URL, enclosingFolder: URL?) -> String {
        let path = standardized(url)
        if let folder = enclosingFolder.map(standardized), folder != path { return folder }
        return (path as NSString).deletingLastPathComponent
    }

    /// `nil` when `path` is not inside `base`.
    static func relativePath(of url: URL, from base: String) -> String? {
        let path = standardized(url)
        if path == base { return "." }
        let prefix = base.hasSuffix("/") ? base : base + "/"
        guard path.hasPrefix(prefix) else { return nil }
        return String(path.dropFirst(prefix.count))
    }

    /// Percent-decoded, symlinks left alone: the path Finder shows is the path
    /// the user expects to paste.
    private static func standardized(_ url: URL) -> String {
        let path = url.standardizedFileURL.path
        guard path.count > 1, path.hasSuffix("/") else { return path }
        return String(path.dropLast())
    }

    // MARK: - Shell quoting

    private static let charactersNeedingQuotes = CharacterSet(charactersIn: " \t\n\r\"'\\$`!#&*()|;<>?[]{}^")
        .union(.controlCharacters)

    /// Single-quotes a path only when a shell would otherwise mangle it. A
    /// leading `~` is left outside the quotes so tilde expansion still happens.
    static func shellQuoted(_ path: String) -> String {
        guard !path.isEmpty else { return "''" }
        guard path.unicodeScalars.contains(where: charactersNeedingQuotes.contains) else { return path }
        if path == "~" { return path }
        if path.hasPrefix("~/") { return "~/" + quote(String(path.dropFirst(2))) }
        return quote(path)
    }

    private static func quote(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}

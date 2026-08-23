import Foundation

/// The hand-off from the extension to the app's View Path panel.
///
/// A URL, because an app extension cannot put a window on screen; opening the
/// container app can.
struct PathViewerRequest: Equatable {
    static let scheme = "copypath"
    private static let host = "view"

    var urls: [URL]
    /// The folder the Finder window was showing, needed to resolve relative
    /// paths the same way the menu would.
    var base: URL?

    init(urls: [URL], base: URL?) {
        self.urls = urls
        self.base = base
    }

    init?(url: URL) {
        guard url.scheme == Self.scheme,
              url.host == Self.host,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }

        let items = components.queryItems ?? []
        let paths = items.filter { $0.name == "path" }.compactMap(\.value)
        guard !paths.isEmpty else { return nil }

        urls = paths.map { URL(fileURLWithPath: $0) }
        base = items.first { $0.name == "base" }?.value.map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    var url: URL? {
        var components = URLComponents()
        components.scheme = Self.scheme
        components.host = Self.host
        var items = urls.map { URLQueryItem(name: "path", value: $0.path) }
        if let base {
            items.append(URLQueryItem(name: "base", value: base.path))
        }
        components.queryItems = items
        return components.url
    }
}

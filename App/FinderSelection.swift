import AppKit

/// What Finder has selected right now, fetched over Apple Events.
///
/// The shortcuts fire while Finder is frontmost, so there is no menu to hand us
/// the URLs the way the extension gets them.
enum FinderSelection {
    enum Failure: Error {
        /// The user has not allowed Copy Path to control Finder, or said no.
        case notPermitted
        case nothingSelected
    }

    private static let script = """
    tell application "Finder"
        set theBase to ""
        try
            set theBase to POSIX path of (target of front window as alias)
        end try
        set thePaths to ""
        try
            repeat with anItem in (get selection)
                set thePaths to thePaths & POSIX path of (anItem as alias) & linefeed
            end repeat
        end try
        return theBase & linefeed & "---" & linefeed & thePaths
    end tell
    """

    static func current() throws -> PathViewerRequest {
        guard let apple = NSAppleScript(source: script) else { throw Failure.notPermitted }
        var error: NSDictionary?
        let output = apple.executeAndReturnError(&error)
        if error != nil { throw Failure.notPermitted }

        let parts = (output.stringValue ?? "").components(separatedBy: "\n---\n")
        let base = parts.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let paths = (parts.count > 1 ? parts[1] : "")
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        let baseURL = base.isEmpty ? nil : URL(fileURLWithPath: base, isDirectory: true)
        // Nothing selected but a window open means the window's folder, which is
        // what right-clicking its background would have given us.
        let urls = paths.isEmpty ? [baseURL].compactMap { $0 } : paths.map { URL(fileURLWithPath: $0) }
        guard !urls.isEmpty else { throw Failure.nothingSelected }

        return PathViewerRequest(urls: urls, base: baseURL)
    }
}

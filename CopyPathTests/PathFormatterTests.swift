import XCTest
@testable import CopyPath

final class PathFormatterTests: XCTestCase {
    private let home = "/Users/tester"
    private lazy var repository = "\(home)/Developer/acme"
    private lazy var probe = DirectoryProbe { [repository] in $0 == repository }

    private func url(_ path: String, isDirectory: Bool = false) -> URL {
        URL(fileURLWithPath: path, isDirectory: isDirectory)
    }

    // MARK: - Absolute

    func testAbsolutePathIsCopiedVerbatim() {
        let text = PathFormatter.absoluteText(
            for: [url("\(repository)/src/main.swift")],
            options: PathOptions(),
            home: home
        )
        XCTAssertEqual(text, "/Users/tester/Developer/acme/src/main.swift")
    }

    func testAbsolutePathAbbreviatesHome() {
        var options = PathOptions()
        options.abbreviateHome = true

        XCTAssertEqual(
            PathFormatter.absoluteText(for: [url("\(home)/Notes/todo.md")], options: options, home: home),
            "~/Notes/todo.md"
        )
        XCTAssertEqual(
            PathFormatter.absoluteText(for: [url(home, isDirectory: true)], options: options, home: home),
            "~"
        )
        XCTAssertEqual(
            PathFormatter.absoluteText(for: [url("/Users/testers-friend/x")], options: options, home: home),
            "/Users/testers-friend/x",
            "A home prefix match must respect path boundaries"
        )
    }

    func testTrailingSlashOnDirectoriesIsDropped() {
        XCTAssertEqual(
            PathFormatter.absoluteText(for: [url("\(repository)/src", isDirectory: true)], options: PathOptions(), home: home),
            "/Users/tester/Developer/acme/src"
        )
    }

    // MARK: - Relative

    func testRelativePathUsesRepositoryRoot() {
        let text = PathFormatter.relativeText(
            for: [url("\(repository)/src/app/main.swift")],
            enclosingFolder: url("\(repository)/src/app", isDirectory: true),
            options: PathOptions(),
            home: home,
            probe: probe
        )
        XCTAssertEqual(text, "src/app/main.swift")
    }

    func testRepositoryFolderItselfResolvesToItsOwnName() {
        let text = PathFormatter.relativeText(
            for: [url(repository, isDirectory: true)],
            enclosingFolder: url("\(home)/Developer", isDirectory: true),
            options: PathOptions(),
            home: home,
            probe: probe
        )
        XCTAssertEqual(text, "acme")
    }

    func testRelativePathFallsBackToEnclosingFolderOutsideARepository() {
        let text = PathFormatter.relativeText(
            for: [url("\(home)/Notes/trip/list.md")],
            enclosingFolder: url("\(home)/Notes", isDirectory: true),
            options: PathOptions(),
            home: home,
            probe: probe
        )
        XCTAssertEqual(text, "trip/list.md")
    }

    func testEnclosingFolderModeStepsUpWhenTheTargetIsTheFolderItself() {
        var options = PathOptions()
        options.relativeBase = .enclosingFolder
        let folder = url("\(repository)/src", isDirectory: true)

        let text = PathFormatter.relativeText(
            for: [folder],
            enclosingFolder: folder,
            options: options,
            home: home,
            probe: probe
        )
        XCTAssertEqual(text, "src")
    }

    func testHomeModeStripsTheHomePrefix() {
        var options = PathOptions()
        options.relativeBase = .homeDirectory

        let text = PathFormatter.relativeText(
            for: [url("\(repository)/README.md")],
            enclosingFolder: url(repository, isDirectory: true),
            options: options,
            home: home,
            probe: probe
        )
        XCTAssertEqual(text, "Developer/acme/README.md")
    }

    func testItemOutsideTheBaseFallsBackToAnAbsolutePath() {
        var options = PathOptions()
        options.relativeBase = .homeDirectory

        let text = PathFormatter.relativeText(
            for: [url("/Applications/Xcode.app", isDirectory: true)],
            enclosingFolder: url("/Applications", isDirectory: true),
            options: options,
            home: home,
            probe: probe
        )
        XCTAssertEqual(text, "/Applications/Xcode.app")
    }

    // MARK: - Multiple items

    func testMultipleItemsUseTheChosenSeparator() {
        let urls = [url("\(repository)/a.swift"), url("\(repository)/b.swift")]
        var options = PathOptions()

        XCTAssertEqual(
            PathFormatter.relativeText(for: urls, enclosingFolder: url(repository, isDirectory: true), options: options, home: home, probe: probe),
            "a.swift\nb.swift"
        )

        options.separator = .space
        XCTAssertEqual(
            PathFormatter.relativeText(for: urls, enclosingFolder: url(repository, isDirectory: true), options: options, home: home, probe: probe),
            "a.swift b.swift"
        )
    }

    // MARK: - Quoting

    func testQuotingOnlyKicksInWhenAShellWouldMisreadThePath() {
        XCTAssertEqual(PathFormatter.shellQuoted("/Users/tester/Notes/todo.md"), "/Users/tester/Notes/todo.md")
        XCTAssertEqual(PathFormatter.shellQuoted("/Users/tester/My Notes/todo.md"), "'/Users/tester/My Notes/todo.md'")
        XCTAssertEqual(PathFormatter.shellQuoted("/tmp/it's here"), "'/tmp/it'\\''s here'")
        XCTAssertEqual(PathFormatter.shellQuoted("/tmp/Ünïcode"), "/tmp/Ünïcode")
    }

    func testTildeStaysOutsideTheQuotesSoExpansionStillWorks() {
        XCTAssertEqual(PathFormatter.shellQuoted("~/My Notes/todo.md"), "~/'My Notes/todo.md'")
        XCTAssertEqual(PathFormatter.shellQuoted("~"), "~")
    }

    func testQuotingCanBeTurnedOff() {
        var options = PathOptions()
        options.quoteWhenNeeded = false

        XCTAssertEqual(
            PathFormatter.absoluteText(for: [url("\(home)/My Notes/todo.md")], options: options, home: home),
            "/Users/tester/My Notes/todo.md"
        )
    }

    // MARK: - Repository lookup

    func testRepositoryRootSearchStartsAtTheEnclosingFolder() {
        XCTAssertEqual(PathFormatter.repositoryRoot(for: url("\(repository)/src/main.swift"), probe: probe), repository)
        XCTAssertNil(
            PathFormatter.repositoryRoot(for: url(repository, isDirectory: true), probe: probe),
            "The repository folder itself belongs to whatever contains it"
        )
        XCTAssertNil(PathFormatter.repositoryRoot(for: url("/"), probe: probe))
    }
}

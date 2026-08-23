import XCTest
@testable import CopyPath

final class PathTargetTests: XCTestCase {
    private let home = "/Users/tester"
    private lazy var repository = "\(home)/Developer/acme"
    private lazy var directories: Set<String> = [home, "\(home)/Developer", repository, "\(repository)/src"]
    private lazy var probe = DirectoryProbe(
        isDirectory: { [directories] in directories.contains($0) },
        isRepositoryRoot: { [repository] in $0 == repository }
    )

    private func url(_ path: String) -> URL { URL(fileURLWithPath: path) }

    func testFolderTargetIsTheItemsFolderForAFile() {
        XCTAssertEqual(
            PathFormatter.url(for: .folder, from: url("\(repository)/src/main.swift"), probe: probe).path,
            "\(repository)/src"
        )
    }

    func testFolderTargetIsTheItemItselfForAFolder() {
        XCTAssertEqual(
            PathFormatter.url(for: .folder, from: url("\(repository)/src"), probe: probe).path,
            "\(repository)/src"
        )
    }

    func testParentTargetStepsUpFromTheFolder() {
        XCTAssertEqual(
            PathFormatter.url(for: .parent, from: url("\(repository)/src/main.swift"), probe: probe).path,
            repository
        )
        XCTAssertEqual(
            PathFormatter.url(for: .parent, from: url("\(repository)/src"), probe: probe).path,
            repository
        )
    }

    func testFolderPathIsCopiedOnceForASelectionInsideOneFolder() {
        let text = PathFormatter.text(
            for: .folder,
            form: .absolute,
            urls: [url("\(repository)/src/a.swift"), url("\(repository)/src/b.swift")],
            enclosingFolder: url("\(repository)/src"),
            options: PathOptions(),
            home: home,
            probe: probe
        )
        XCTAssertEqual(text, "\(repository)/src")
    }

    func testRelativeFolderPathIsMeasuredFromTheRepositoryRoot() {
        let text = PathFormatter.text(
            for: .folder,
            form: .relative,
            urls: [url("\(repository)/src/main.swift")],
            enclosingFolder: url("\(repository)/src"),
            options: PathOptions(),
            home: home,
            probe: probe
        )
        XCTAssertEqual(text, "src")
    }

    func testViewerRequestSurvivesTheURLRoundTrip() throws {
        let request = PathViewerRequest(
            urls: [url("\(repository)/src/my file.swift"), url("\(repository)/README.md")],
            base: url("\(repository)/src")
        )
        let url = try XCTUnwrap(request.url)
        XCTAssertEqual(url.scheme, "copypath")

        let restored = try XCTUnwrap(PathViewerRequest(url: url))
        XCTAssertEqual(restored.urls.map(\.path), request.urls.map(\.path))
        XCTAssertEqual(restored.base?.path, request.base?.path)
    }

    func testUnrelatedURLsAreNotViewerRequests() {
        XCTAssertNil(PathViewerRequest(url: url("/tmp/file.txt")))
        XCTAssertNil(PathViewerRequest(url: URL(string: "copypath://view")!))
    }

    func testEveryActionHasADistinctDefaultTitle() {
        let titles = MenuEntry.Action.allCases.map(\.defaultTitle)
        XCTAssertEqual(Set(titles).count, titles.count)
    }
}

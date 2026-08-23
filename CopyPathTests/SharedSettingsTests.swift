import XCTest
@testable import CopyPath

final class SharedSettingsTests: XCTestCase {
    func testDefaultsAreReturnedForAnEmptyDomain() {
        let settings = SharedSettings(domain: "com.schachte.CopyPathTests.\(UUID().uuidString)")
        defer { settings.reset() }

        XCTAssertEqual(settings.load(), PathOptions())
    }

    func testOptionsSurviveARoundTrip() {
        let settings = SharedSettings(domain: "com.schachte.CopyPathTests.\(UUID().uuidString)")
        defer { settings.reset() }

        var options = PathOptions()
        options.relativeBase = .homeDirectory
        options.abbreviateHome = true
        options.quoteWhenNeeded = false
        options.separator = .space
        settings.save(options)

        XCTAssertEqual(settings.load(), options)
    }

    func testResetRestoresDefaults() {
        let settings = SharedSettings(domain: "com.schachte.CopyPathTests.\(UUID().uuidString)")
        var options = PathOptions()
        options.abbreviateHome = true
        settings.save(options)

        settings.reset()

        XCTAssertEqual(settings.load(), PathOptions())
    }
}

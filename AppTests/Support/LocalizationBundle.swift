import Foundation
import Testing

/// One language's `.lproj` of the app bundle, so a test reads that language's string tables no matter which
/// language the machine prefers.
enum LocalizationBundle {
    static func bundle(for language: String) throws -> Bundle {
        let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    /// One language's `.lproj` of a package's resource bundle inside the app (`CoreKit_CoreKit`, …), for strings a kit
    /// builds in the test process's own language, such as an error's `localizedDescription`.
    static func packageBundle(_ name: String, for language: String) throws -> Bundle {
        let package = try #require(Bundle.main.url(forResource: name, withExtension: "bundle").flatMap(Bundle.init))
        let path = try #require(package.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }
}

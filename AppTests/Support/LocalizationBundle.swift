import Foundation
import Testing

/// One language's `.lproj` of the app bundle, so a test reads that language's string tables no matter which
/// language the machine prefers.
enum LocalizationBundle {
    static func bundle(for language: String) throws -> Bundle {
        let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }
}

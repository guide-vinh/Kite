import Foundation
@testable import ProcessKit
import Testing

/// Sanity checks of the real system sources. Assertions compare against other system APIs, never literals.
struct LoginShellSystemValuesLiveTests {
    private let values = LoginShellSystemValues.live()

    @Test func defaultSearchPathIsNonEmptyAndAbsolute() throws {
        let path = try #require(values.defaultSearchPath())
        let entries = path.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        #expect(!entries.isEmpty)
        for entry in entries {
            #expect((entry as NSString).isAbsolutePath, "PATH entry is not absolute")
        }
    }

    @Test func homeMatchesFoundation() throws {
        let home = try #require(values.accountHome())
        #expect(URL(fileURLWithPath: home).standardizedFileURL.path
            == FileManager.default.homeDirectoryForCurrentUser.standardizedFileURL.path)
    }

    @Test func userNameMatchesFoundation() throws {
        let user = try #require(values.accountUserName())
        #expect(user == NSUserName())
    }

    @Test func temporaryDirectoryExists() throws {
        let temporaryDirectory = try #require(values.temporaryDirectory())
        var isDirectory: ObjCBool = false
        #expect(FileManager.default.fileExists(atPath: temporaryDirectory, isDirectory: &isDirectory))
        #expect(isDirectory.boolValue)
    }
}

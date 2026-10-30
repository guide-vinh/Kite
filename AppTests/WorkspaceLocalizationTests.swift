import CoreKit
import Foundation
@testable import Kite
import Testing

/// The `Workspace` string table (step 7b) ships complete English and Vietnamese tables.
struct WorkspaceLocalizationTests {
    private static let tableName = "Workspace"

    private func table(for language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: Self.tableName,
            ofType: "strings",
            inDirectory: nil,
            forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test func everyEnglishKeyExistsInVietnamese() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        #expect(!english.isEmpty)
        #expect(Set(english.keys).subtracting(vietnamese.keys).isEmpty)
        #expect(vietnamese.values.allSatisfy { !$0.isEmpty })
    }

    @Test func englishValuesDifferFromTheirKeys() throws {
        let english = try table(for: "en")
        for (key, value) in english {
            #expect(!value.isEmpty, "\(key) is empty")
            #expect(value != key, "\(key) has no English text")
        }
    }

    @Test func submoduleBadgeIsLocalized() throws {
        #expect(try table(for: "en")["git.change.submodule"] == "Submodule")
        #expect(try table(for: "vi")["git.change.submodule"] == "Mô-đun con")
    }

    @Test func formattedMessagesAreLocalized() {
        let message = FileInfoError.unreadable(path: "/tmp/missing.txt").errorDescription ?? ""
        #expect(message.contains("/tmp/missing.txt"))
        #expect(!message.hasPrefix("fileInfo."))
    }
}

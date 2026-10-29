@testable import CoreKit
import Foundation
import Testing

struct TerminalErrorTests {
    private static let parentName = "parent-folder-name"
    private static let folder = FileManager.default.temporaryDirectory
        .appending(path: parentName)
        .appending(path: "project-folder")
    private static let shell = FileManager.default.temporaryDirectory
        .appending(path: parentName)
        .appending(path: "shell-name")

    static let allCases: [TerminalError] = [
        .noUsableShell,
        .workingDirectoryMissing(folder),
        .startFailed(shell: shell),
    ]

    @Test(arguments: allCases)
    func descriptionIsNonEmptyWithoutPlaceholdersOrFullPaths(terminalError error: TerminalError) throws {
        let description = try #require(error.errorDescription)
        #expect(!description.isEmpty)
        #expect(!description.contains("%@"))
        #expect(!description.contains(Self.parentName))
        #expect(!description.contains("/"))
    }

    @Test func workingDirectoryMissingNamesOnlyTheFolder() throws {
        let description = try #require(Self.allCases[1].errorDescription)
        #expect(description.contains("project-folder"))
    }

    @Test func startFailedNamesOnlyTheShell() throws {
        let description = try #require(Self.allCases[2].errorDescription)
        #expect(description.contains("shell-name"))
    }

    @Test(arguments: [
        "No usable shell was found. Check the login shell set for your user account.",
        "The folder “%@” does not exist or is not a folder.",
        "Could not start the shell “%@”.",
    ])
    func vietnameseTranslationExistsAndDiffersFromEnglish(key: String) throws {
        let english = try Self.localized(key, language: "en")
        let vietnamese = try Self.localized(key, language: "vi")
        #expect(english == key)
        #expect(vietnamese != key)
        #expect(vietnamese != english)
        #expect(!vietnamese.isEmpty)
    }

    @Test func equatableComparesAssociatedValues() {
        #expect(Self.allCases[1] == .workingDirectoryMissing(Self.folder))
        #expect(Self.allCases[1] != .workingDirectoryMissing(Self.shell))
        #expect(Self.allCases[2] == .startFailed(shell: Self.shell))
        #expect(Self.allCases[2] != .startFailed(shell: Self.folder))
        #expect(TerminalError.noUsableShell != .startFailed(shell: Self.shell))
    }

    private static func localized(_ key: String, language: String) throws -> String {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        return bundle.localizedString(forKey: key, value: nil, table: "TerminalErrors")
    }
}

import Foundation
@testable import Kite
import Testing

/// Runs against a real temporary directory, removed afterwards.
final class FileManagerFolderValidatorTests {
    private let root: URL
    private let validator = FileManagerFolderValidator()

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(
            path: "kite-validator-\(UUID().uuidString)",
            directoryHint: .isDirectory
        )
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    deinit {
        do {
            try FileManager.default.removeItem(at: root)
        } catch {
            Issue.record("Could not remove temp dir: \(error)")
        }
    }

    @Test func existingDirectoryIsAccepted() async throws {
        let folder = root.appending(path: "my project ü", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: false)
        let result = try await validator.validateDirectory(folder)
        #expect(result == folder.resolvingSymlinksInPath())
        #expect(result.hasDirectoryPath)
        #expect(await validator.isExistingDirectory(folder))
    }

    @Test func missingPathIsNotFound() async {
        let missing = root.appending(path: "missing", directoryHint: .isDirectory)
        await #expect(throws: ProjectOpenError.notFound(path: missing.path(percentEncoded: false))) {
            try await self.validator.validateDirectory(missing)
        }
        #expect(await !validator.isExistingDirectory(missing))
    }

    @Test func regularFileIsNotADirectory() async throws {
        let file = root.appending(path: "file.txt", directoryHint: .notDirectory)
        try Data("x".utf8).write(to: file)
        await #expect(throws: ProjectOpenError.notADirectory(path: file.path(percentEncoded: false))) {
            try await self.validator.validateDirectory(file)
        }
        #expect(await !validator.isExistingDirectory(file))
    }

    @Test func symlinkToDirectoryResolvesToCanonicalURL() async throws {
        let target = root.appending(path: "target", directoryHint: .isDirectory)
        let link = root.appending(path: "link", directoryHint: .notDirectory)
        try FileManager.default.createDirectory(at: target, withIntermediateDirectories: false)
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: target)
        let viaLink = try await validator.validateDirectory(link)
        let direct = try await validator.validateDirectory(target)
        #expect(viaLink == direct)
        #expect(viaLink.lastPathComponent == "target")
    }
}

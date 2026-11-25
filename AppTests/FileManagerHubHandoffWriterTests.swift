import Foundation
@testable import Kite
import Testing

/// G9: the handoff writer in a temporary hub (never the user's): unique names, the folder made on first use, and no
/// overwrite, also of a file or a dangling link that appeared after the name was picked.
struct FileManagerHubHandoffWriterTests {
    private static let created = Date(timeIntervalSince1970: 1_795_000_000)
    private let writer = FileManagerHubHandoffWriter()

    private func temporaryHub() throws -> URL {
        let hub = FileManager.default.temporaryDirectory
            .appending(path: "kite-handoff-tests-\(UUID().uuidString)/Kite Hub", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: hub, withIntermediateDirectories: true)
        return hub
    }

    private func remove(_ hub: URL) {
        do {
            try FileManager.default.removeItem(at: hub.deletingLastPathComponent())
        } catch {
            Issue.record("cleanup: \(error)")
        }
    }

    @Test func theFirstNameMakesTheFolderAndWrites() async throws {
        let hub = try temporaryHub()
        defer { remove(hub) }
        let file = try await writer.freeFile(in: hub, created: Self.created, project: "Dự án")
        #expect(file.lastPathComponent == "20261118T110640Z-du-an.md")
        try await writer.write("# Kite handoff\nghi chú\n", to: file)
        #expect(try String(contentsOf: file, encoding: .utf8) == "# Kite handoff\nghi chú\n")
        #expect(file.deletingLastPathComponent().lastPathComponent == HubHandoffFileName.folderName)
    }

    @Test func takenNamesAreSkipped() async throws {
        let hub = try temporaryHub()
        defer { remove(hub) }
        let first = try await writer.freeFile(in: hub, created: Self.created, project: "harbor")
        try await writer.write("one", to: first)
        let second = try await writer.freeFile(in: hub, created: Self.created, project: "harbor")
        #expect(second.lastPathComponent == "20261118T110640Z-harbor-2.md")
        try await writer.write("two", to: second)
        #expect(try String(contentsOf: first, encoding: .utf8) == "one")
        #expect(try String(contentsOf: second, encoding: .utf8) == "two")
    }

    @Test func aFileThatAppearedIsNeverOverwritten() async throws {
        let hub = try temporaryHub()
        defer { remove(hub) }
        let file = try await writer.freeFile(in: hub, created: Self.created, project: "harbor")
        try await writer.write("theirs", to: file)
        await #expect(throws: HubHandoffError.fileExists(path: file.path(percentEncoded: false))) {
            try await writer.write("mine", to: file)
        }
        #expect(try String(contentsOf: file, encoding: .utf8) == "theirs")
    }

    @Test func aDanglingLinkCountsAsTakenAndIsNotFollowed() async throws {
        let hub = try temporaryHub()
        defer { remove(hub) }
        let file = try await writer.freeFile(in: hub, created: Self.created, project: "harbor")
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let target = hub.appending(path: "outside.txt")
        try FileManager.default.createSymbolicLink(at: file, withDestinationURL: target)
        let next = try await writer.freeFile(in: hub, created: Self.created, project: "harbor")
        #expect(next != file, "the link's name is taken")
        await #expect(throws: HubHandoffError.self) {
            try await writer.write("mine", to: file)
        }
        #expect(!FileManager.default.fileExists(atPath: target.path(percentEncoded: false)), "nothing written there")
    }

    @Test func everyNameTakenIsAnError() async throws {
        let hub = try temporaryHub()
        defer { remove(hub) }
        for attempt in 1 ... Limits.hubHandoffNameAttempts {
            let name = HubHandoffFileName.name(created: Self.created, project: "harbor", attempt: attempt)
            try await writer.write("x", to: HubHandoffFileName.folder(in: hub).appending(path: name))
        }
        await #expect(throws: HubHandoffError.noFreeName(
            folder: HubHandoffFileName.folder(in: hub).path(percentEncoded: false)
        )) {
            _ = try await writer.freeFile(in: hub, created: Self.created, project: "harbor")
        }
    }

    @Test func anUnwritableFolderIsAWriteError() async throws {
        let hub = try temporaryHub()
        defer { remove(hub) }
        // A file where the handoff folder should be: the folder cannot be made.
        try Data("x".utf8).write(to: HubHandoffFileName.folder(in: hub).deletingLastPathComponent()
            .appending(path: HubHandoffFileName.folderName, directoryHint: .notDirectory))
        let file = HubHandoffFileName.folder(in: hub).appending(path: "a.md")
        await #expect {
            try await writer.write("x", to: file)
        } throws: { error in
            guard case .writeFailed? = error as? HubHandoffError else {
                return false
            }
            return true
        }
    }
}

import Foundation
@testable import Kite
import os
import Testing

/// CHATIMAGE: the composer's temp files: written under the app's own folder (user-only), kept while young, removed
/// once older than the retention, at a cleanup and at the next save. Each test has a temp folder of its own.
struct FileManagerChatImageStoreTests {
    private let root: URL
    private let folder: URL

    init() throws {
        root = FileManager.default.temporaryDirectory
            .appendingPathComponent("ChatImageStoreTests-\(UUID().uuidString)", isDirectory: true)
        folder = FileManagerChatImageStore.folder(bundleID: "com.example.kite", temporaryDirectory: root)
    }

    private func store(now: Date = Date()) -> FileManagerChatImageStore {
        FileManagerChatImageStore(
            folder: folder, retention: .seconds(60), now: { now },
            logger: Logger(subsystem: "kite.tests", category: "ChatImageStore")
        )
    }

    private func cleanUp() {
        // `try?`: the test's own temp folder; a leftover is harmless.
        try? FileManager.default.removeItem(at: root)
    }

    @Test func theFolderIsTheBundlesOwnUnderTheTempFolder() {
        #expect(folder.path(percentEncoded: false).hasSuffix("/com.example.kite/ChatImages/"))
        #expect(folder.path(percentEncoded: false).hasPrefix(root.path(percentEncoded: false)))
    }

    @Test func saveWritesTheBytesToANewFileOnlyTheUserCanOpen() async throws {
        defer { cleanUp() }
        let data = Data([1, 2, 3])
        let file = try await store().save(data, format: .png)
        #expect(file.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL)
        #expect(file.pathExtension == "png")
        #expect(try Data(contentsOf: file) == data)
        let other = try await store().save(data, format: .jpeg)
        #expect(other != file && other.pathExtension == "jpeg")
        let attributes = try FileManager.default.attributesOfItem(atPath: folder.path)
        #expect((attributes[.posixPermissions] as? NSNumber)?.intValue == 0o700)
    }

    @Test func aFileStaysUntilItIsOlderThanTheRetention() async throws {
        defer { cleanUp() }
        let file = try await store().save(Data([1]), format: .gif)
        await store(now: Date().addingTimeInterval(30)).removeExpired()
        #expect(FileManager.default.fileExists(atPath: file.path), "still in use")
        await store(now: Date().addingTimeInterval(120)).removeExpired()
        #expect(!FileManager.default.fileExists(atPath: file.path), "past the retention")
    }

    @Test func theNextSaveRemovesExpiredFiles() async throws {
        defer { cleanUp() }
        let old = try await store().save(Data([1]), format: .png)
        try FileManager.default.setAttributes(
            [.modificationDate: Date().addingTimeInterval(-600)], ofItemAtPath: old.path
        )
        let new = try await store().save(Data([2]), format: .png)
        #expect(!FileManager.default.fileExists(atPath: old.path))
        #expect(FileManager.default.fileExists(atPath: new.path))
    }

    @Test func cleanupWithoutAFolderDoesNothing() async {
        await store().removeExpired()
        #expect(!FileManager.default.fileExists(atPath: folder.path))
    }
}

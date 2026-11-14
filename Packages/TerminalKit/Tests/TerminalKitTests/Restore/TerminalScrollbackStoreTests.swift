import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// `TerminalScrollbackStore` (brief 49 Peer 5, FR-TERM-25) in a temp folder: write, read once, delete, permissions,
/// orphan cleanup once per run, and files Kite did not write.
struct TerminalScrollbackStoreTests {
    private static let maxBytes = 1024
    /// The fixed clock of every store here: 11 Nov 2026, 09:41 UTC.
    private static let savedAt = Date(timeIntervalSince1970: 1_794_390_060)

    private static func makeStore(_ folder: URL, now: @escaping @Sendable () -> Date = { savedAt })
        -> TerminalScrollbackStore
    {
        TerminalScrollbackStore(folder: folder, maxFileBytes: maxBytes, now: now)
    }

    private static func makeFolder() -> URL {
        FileManager.default.temporaryDirectory
            .appending(path: "ScrollbackStoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
            .appending(path: "Scrollback", directoryHint: .isDirectory)
    }

    private static func permissions(of url: URL) throws -> Int16? {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
        return (attributes[.posixPermissions] as? NSNumber)?.int16Value
    }

    private static func file(_ id: UUID, in folder: URL) -> URL {
        folder.appending(path: "\(id.uuidString).txt", directoryHint: .notDirectory)
    }

    private static func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }

    @Test func savedTextIsReadOnceThenGone() async throws {
        let folder = Self.makeFolder()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) } // Test cleanup only.
        let store = Self.makeStore(folder)
        let id = UUID()
        let text = "$ make test\nTiếng Việt 日本語 👩‍💻\n\nok"
        try await store.save(text, id: id)
        #expect(Self.exists(Self.file(id, in: folder)))
        #expect(try await store.take(id: id) == TerminalSavedScrollback(text: text, savedAt: Self.savedAt))
        #expect(!Self.exists(Self.file(id, in: folder)))
        #expect(try await store.take(id: id) == nil)
    }

    @Test func folderIsPrivateAndFilesAre0600() async throws {
        let folder = Self.makeFolder()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) } // Test cleanup only.
        let store = Self.makeStore(folder)
        let id = UUID()
        try await store.save("one", id: id)
        #expect(try Self.permissions(of: folder) == 0o700)
        #expect(try Self.permissions(of: Self.file(id, in: folder)) == 0o600)
        try await store.save("two", id: id) // Rewritten atomically: still 0600, new text.
        #expect(try Self.permissions(of: Self.file(id, in: folder)) == 0o600)
        #expect(try await store.take(id: id)?.text == "two")
    }

    @Test func removeDeletesOnlyTheGivenFilesAndIgnoresMissingOnes() async throws {
        let folder = Self.makeFolder()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) } // Test cleanup only.
        let store = Self.makeStore(folder)
        let kept = UUID()
        let removed = UUID()
        try await store.save("kept", id: kept)
        try await store.save("removed", id: removed)
        try await store.remove(ids: [removed, UUID()])
        #expect(!Self.exists(Self.file(removed, in: folder)))
        #expect(try await store.take(id: kept)?.text == "kept")
    }

    @Test func orphansGoOncePerRunOtherFilesAreNeverTouched() async throws {
        let folder = Self.makeFolder()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) } // Test cleanup only.
        let store = Self.makeStore(folder)
        let referenced = UUID()
        let orphan = UUID()
        try await store.save("referenced", id: referenced)
        try await store.save("orphan", id: orphan)
        let foreign = folder.appending(path: "notes.txt", directoryHint: .notDirectory)
        try Data("not ours".utf8).write(to: foreign)
        try await store.removeOrphans(keeping: [referenced])
        #expect(!Self.exists(Self.file(orphan, in: folder)))
        #expect(Self.exists(Self.file(referenced, in: folder)))
        #expect(Self.exists(foreign))
        let later = UUID()
        try await store.save("later", id: later)
        try await store.removeOrphans(keeping: []) // Second call of the run: nothing happens.
        #expect(Self.exists(Self.file(later, in: folder)))
        #expect(Self.exists(Self.file(referenced, in: folder)))
    }

    @Test func orphanCleanupWithoutAFolderDoesNothing() async throws {
        let folder = Self.makeFolder()
        let store = Self.makeStore(folder)
        try await store.removeOrphans(keeping: [])
        #expect(!Self.exists(folder))
    }

    @Test func aFileKiteDidNotWriteIsRefusedAndDeleted() async throws {
        let folder = Self.makeFolder()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) } // Test cleanup only.
        let store = Self.makeStore(folder)
        let large = UUID()
        let binary = UUID()
        try await store.save(String(repeating: "x", count: Self.maxBytes + 1), id: large)
        try Data([0xFF, 0xFE, 0x00, 0xC3]).write(to: Self.file(binary, in: folder))
        await #expect(throws: TerminalScrollbackError.cannotRead(folder: folder)) {
            try await store.take(id: large)
        }
        await #expect(throws: TerminalScrollbackError.cannotRead(folder: folder)) {
            try await store.take(id: binary)
        }
        #expect(!Self.exists(Self.file(large, in: folder)))
        #expect(!Self.exists(Self.file(binary, in: folder)))
    }

    @Test func anUnwritableFolderIsATypedError() async throws {
        let parent = Self.makeFolder().deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parent, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: parent) } // Test cleanup only.
        try Data("a file, not a folder".utf8).write(to: parent.appending(path: "blocked", directoryHint: .notDirectory))
        let folder = parent.appending(path: "blocked", directoryHint: .isDirectory)
        let store = Self.makeStore(folder)
        await #expect(throws: TerminalScrollbackError.cannotWrite(folder: folder)) {
            try await store.save("text", id: UUID())
        }
        #expect(TerminalScrollbackError.cannotWrite(folder: folder).errorDescription?.contains("blocked") == true)
        #expect(TerminalScrollbackError.cannotRead(folder: folder).errorDescription?.contains("blocked") == true)
    }

    /// The separator of a restored tab shows when its output was saved: the store dates each save with its clock and
    /// reads the date back from the file's header (stripped from the text).
    @Test func eachSaveKeepsItsOwnTimeAndTheHeaderIsStripped() async throws {
        let folder = Self.makeFolder()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) } // Test cleanup only.
        let clock = FakeClock(Self.savedAt)
        let store = Self.makeStore(folder, now: { clock.now })
        let first = UUID()
        let second = UUID()
        try await store.save("first\nline", id: first)
        clock.now = Self.savedAt.addingTimeInterval(3600)
        try await store.save("second", id: second)
        clock.now = Self.savedAt.addingTimeInterval(86400) // The restore, a day later, does not date anything.
        let raw = try String(contentsOf: Self.file(first, in: folder), encoding: .utf8)
        #expect(raw.hasPrefix("kite-scrollback 1 1794390060.000\n"))
        #expect(try await store.take(id: first) == TerminalSavedScrollback(text: "first\nline", savedAt: Self.savedAt))
        let later = TerminalSavedScrollback(text: "second", savedAt: Self.savedAt.addingTimeInterval(3600))
        #expect(try await store.take(id: second) == later)
    }

    @Test(arguments: [
        "no header at all", "kite-scrollback 2 1794390060\ntext", "kite-scrollback 1 soon\ntext",
        "kite-scrollback 1 inf\ntext", "other 1 1794390060\ntext", "kite-scrollback 1 1794390060",
    ])
    func aFileWithoutAWellFormedHeaderIsRefused(content: String) async throws {
        let folder = Self.makeFolder()
        defer { try? FileManager.default.removeItem(at: folder.deletingLastPathComponent()) } // Test cleanup only.
        let store = Self.makeStore(folder)
        try await store.save("makes the folder", id: UUID())
        let id = UUID()
        try Data(content.utf8).write(to: Self.file(id, in: folder))
        await #expect(throws: TerminalScrollbackError.cannotRead(folder: folder)) {
            try await store.take(id: id)
        }
        #expect(!Self.exists(Self.file(id, in: folder)))
    }

    @Test func onlyUUIDFileNamesAreOurs() {
        let id = UUID()
        #expect(TerminalScrollbackStore.id(ofFileNamed: "\(id.uuidString).txt") == id)
        #expect(TerminalScrollbackStore.id(ofFileNamed: "\(id.uuidString).log") == nil)
        #expect(TerminalScrollbackStore.id(ofFileNamed: "notes.txt") == nil)
        #expect(TerminalScrollbackStore.id(ofFileNamed: ".DS_Store") == nil)
    }
}

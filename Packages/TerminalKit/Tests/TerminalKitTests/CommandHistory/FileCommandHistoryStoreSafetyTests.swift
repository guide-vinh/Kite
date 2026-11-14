import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// The command history's file safety (brief 49 Peer 2, FR-TERM-20): damaged files, clear, remove, permissions and
/// the write debounce.
struct FileCommandHistoryStoreSafetyTests {
    private typealias Fixture = CommandHistoryStoreFixture
    private static let damaged = Data("{ not json".utf8)

    @Test func aDamagedFileThrowsAndIsNotOverwrittenByLaterRecords() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        try FileManager.default.createDirectory(at: fixture.folder, withIntermediateDirectories: true)
        try Self.damaged.write(to: fixture.file(of: fixture.alpha))
        let store = fixture.makeStore()
        await #expect(throws: CommandHistoryError.unreadable) {
            try await store.entries(project: fixture.alpha)
        }
        await store.record(Fixture.command("swift build"), project: fixture.alpha)
        await store.flush()
        #expect(try Data(contentsOf: fixture.file(of: fixture.alpha)) == Self.damaged)
        await #expect(throws: CommandHistoryError.unreadable) {
            try await store.remove(command: "swift build", project: fixture.alpha)
        }
        #expect(try Data(contentsOf: fixture.file(of: fixture.alpha)) == Self.damaged)
    }

    @Test func aFileFromANewerFormatIsUnreadableAndKept() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        try FileManager.default.createDirectory(at: fixture.folder, withIntermediateDirectories: true)
        let path = CommandHistoryFile.canonicalPath(of: fixture.alpha)
        let newer = Data(#"{"version":99,"project":"\#(path)","entries":[]}"#.utf8)
        try newer.write(to: fixture.file(of: fixture.alpha))
        let store = fixture.makeStore()
        await #expect(throws: CommandHistoryError.unreadable) {
            try await store.entries(project: fixture.alpha)
        }
        await store.record(Fixture.command("make"), project: fixture.alpha)
        await store.flush()
        #expect(try Data(contentsOf: fixture.file(of: fixture.alpha)) == newer)
    }

    @Test func clearDeletesTheFileEvenWhenDamagedAndRecordingStartsAgain() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        try FileManager.default.createDirectory(at: fixture.folder, withIntermediateDirectories: true)
        try Self.damaged.write(to: fixture.file(of: fixture.alpha))
        let store = fixture.makeStore()
        try await store.clear(project: fixture.alpha)
        #expect(!FileManager.default.fileExists(atPath: fixture.file(of: fixture.alpha).path(percentEncoded: false)))
        #expect(try await store.entries(project: fixture.alpha).isEmpty)
        await store.record(Fixture.command("make test"), project: fixture.alpha)
        await store.flush()
        #expect(try await fixture.makeStore().entries(project: fixture.alpha).map(\.command) == ["make test"])
    }

    @Test func clearKeepsOtherProjects() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore()
        await store.record(Fixture.command("swift build"), project: fixture.alpha)
        await store.record(Fixture.command("git status"), project: fixture.beta)
        await store.flush()
        try await store.clear(project: fixture.alpha)
        #expect(try await fixture.makeStore().entries(project: fixture.alpha).isEmpty)
        #expect(try await fixture.makeStore().entries(project: fixture.beta).map(\.command) == ["git status"])
    }

    @Test func removeForgetsOneEntryAndSavesAtOnce() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore(debounce: .seconds(60))
        await store.record(Fixture.command("swift build"), project: fixture.alpha)
        await store.record(Fixture.command("git status"), project: fixture.alpha)
        try await store.remove(command: "swift build", project: fixture.alpha)
        #expect(try await store.entries(project: fixture.alpha).map(\.command) == ["git status"])
        #expect(try await fixture.makeStore().entries(project: fixture.alpha).map(\.command) == ["git status"])
    }

    @Test func theFolderIsPrivateAndFilesAreOwnerOnly() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore()
        await store.record(Fixture.command("swift build"), project: fixture.alpha)
        await store.flush()
        #expect(try fixture.permissions(of: fixture.folder) == 0o700)
        #expect(try fixture.permissions(of: fixture.file(of: fixture.alpha)) == 0o600)
        let leftovers = try FileManager.default.contentsOfDirectory(atPath: fixture.folder.path(percentEncoded: false))
        #expect(leftovers == [fixture.file(of: fixture.alpha).lastPathComponent])
    }

    @Test func manyRecordsWithinTheDebounceAreOneWrite() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore(debounce: Fixture.shortDebounce)
        for index in 0 ..< 20 {
            await store.record(Fixture.command("echo \(index)"), project: fixture.alpha)
        }
        #expect(await store.fileWriteCount == 0)
        try await Task.sleep(for: Fixture.shortDebounce * 4)
        #expect(await store.fileWriteCount == 1)
        #expect(try await fixture.makeStore().entries(project: fixture.alpha).count == 20)
    }

    @Test func flushWritesAtOnceAndOnlyOnce() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore(debounce: .seconds(60))
        await store.record(Fixture.command("swift build"), project: fixture.alpha)
        await store.record(Fixture.command("git status"), project: fixture.beta)
        #expect(await store.fileWriteCount == 0)
        await store.flush()
        #expect(await store.fileWriteCount == 2)
        await store.flush() // Nothing unsaved: no write.
        #expect(await store.fileWriteCount == 2)
        #expect(try await fixture.makeStore().entries(project: fixture.beta).map(\.command) == ["git status"])
    }

    @Test func theStandardWriteDebounceIsOneSecond() {
        #expect(TerminalKitTiming.commandHistoryWriteDebounce == .seconds(1))
        #expect(TerminalKitLimits.maxCommandHistoryCommandBytes == 8 * 1024)
    }
}

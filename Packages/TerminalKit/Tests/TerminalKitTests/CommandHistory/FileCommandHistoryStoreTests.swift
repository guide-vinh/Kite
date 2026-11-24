import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// The command history on disk (brief 49 Peer 2, FR-TERM-20), in a temporary folder.
struct FileCommandHistoryStoreTests {
    private typealias Fixture = CommandHistoryStoreFixture

    @Test func entriesComeBackInANewStoreAfterAFlush() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore()
        await store.record(Fixture.command("swift build", at: 1), project: fixture.alpha)
        await store.record(Fixture.command("make test", at: 2, exit: 2), project: fixture.alpha)
        await store.flush()

        let relaunched = fixture.makeStore()
        let entries = try await relaunched.entries(project: fixture.alpha)
        #expect(entries == [
            CommandHistoryEntry(
                command: "make test", lastRunAt: Fixture.start.addingTimeInterval(2), lastExitStatus: 2, runCount: 1
            ),
            CommandHistoryEntry(
                command: "swift build", lastRunAt: Fixture.start.addingTimeInterval(1), lastExitStatus: 0, runCount: 1
            ),
        ])
    }

    @Test func theSameTextIsOneEntryMovedToTheTopWithItsCount() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore()
        await store.record(Fixture.command("git status", at: 1), project: fixture.alpha)
        await store.record(Fixture.command("swift build", at: 2), project: fixture.alpha)
        await store.record(Fixture.command("git status", at: 3, exit: 1), project: fixture.alpha)
        let entries = try await store.entries(project: fixture.alpha)
        #expect(entries.map(\.command) == ["git status", "swift build"])
        #expect(entries.first?.runCount == 2)
        #expect(entries.first?.lastExitStatus == 1)
        #expect(entries.first?.lastRunAt == Fixture.start.addingTimeInterval(3))
        // Exact text only: another spacing is another command.
        await store.record(Fixture.command("git  status", at: 4), project: fixture.alpha)
        #expect(try await store.entries(project: fixture.alpha).count == 3)
    }

    @Test(arguments: [" echo secret", "", "   ", "\n", String(repeating: "x", count: 8 * 1024 + 1)])
    func textThatMustNotBeKeptIsDropped(text: String) async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore()
        await store.record(Fixture.command(text), project: fixture.alpha)
        await store.flush()
        #expect(try await store.entries(project: fixture.alpha).isEmpty)
        #expect(!FileManager.default.fileExists(atPath: fixture.file(of: fixture.alpha).path(percentEncoded: false)))
    }

    @Test func aCommandOfExactlyTheLimitIsKept() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore()
        let text = String(repeating: "é", count: 4 * 1024) // 8 KiB of UTF-8.
        await store.record(Fixture.command(text), project: fixture.alpha)
        #expect(try await store.entries(project: fixture.alpha).map(\.command) == [text])
    }

    @Test func aProjectKeepsAtMostAThousandEntriesAndTheOldestGo() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore(debounce: .seconds(60))
        for index in 0 ... TerminalKitLimits.maxCommandHistoryEntries {
            await store.record(Fixture.command("echo \(index)", at: Double(index)), project: fixture.alpha)
        }
        await store.flush()
        let entries = try await fixture.makeStore().entries(project: fixture.alpha)
        #expect(TerminalKitLimits.maxCommandHistoryEntries == 1000)
        #expect(entries.count == 1000)
        #expect(entries.first?.command == "echo 1000")
        #expect(entries.last?.command == "echo 1")
    }

    @Test func atMostTwoHundredProjectFilesAndTheLeastRecentlyWrittenGo() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore(debounce: .seconds(60))
        #expect(TerminalKitLimits.maxCommandHistoryProjects == 200)
        var projects: [URL] = []
        for index in 0 ..< TerminalKitLimits.maxCommandHistoryProjects {
            let project = fixture.root.appending(path: "many/p\(index)", directoryHint: .isDirectory)
            projects.append(project)
            await store.record(Fixture.command("make"), project: project)
        }
        await store.flush()
        for (index, project) in projects.enumerated() { // p0 is the oldest file.
            try FileManager.default.setAttributes(
                [.modificationDate: Fixture.start.addingTimeInterval(Double(index))],
                ofItemAtPath: fixture.file(of: project).path(percentEncoded: false)
            )
        }
        await store.record(Fixture.command("make"), project: fixture.alpha)
        await store.flush()
        let names = try Set(fixture.historyFiles().map(\.lastPathComponent))
        #expect(names.count == 200)
        #expect(!names.contains(fixture.file(of: projects[0]).lastPathComponent))
        #expect(names.contains(fixture.file(of: projects[1]).lastPathComponent))
        #expect(names.contains(fixture.file(of: fixture.alpha).lastPathComponent))
    }

    @Test func aFileHoldingAnotherProjectsPathIsNotUsed() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore()
        await store.record(Fixture.command("swift build"), project: fixture.beta)
        await store.flush()
        try FileManager.default.copyItem(at: fixture.file(of: fixture.beta), to: fixture.file(of: fixture.alpha))
        #expect(try await fixture.makeStore().entries(project: fixture.alpha).isEmpty)
        #expect(try await fixture.makeStore().entries(project: fixture.beta).map(\.command) == ["swift build"])
    }

    @Test func projectsAreKeptApartAndTheFileNameIsTheSHA256OfThePath() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let store = fixture.makeStore()
        await store.record(Fixture.command("swift build"), project: fixture.alpha)
        await store.record(Fixture.command("git status"), project: fixture.beta)
        #expect(try await store.entries(project: fixture.alpha).map(\.command) == ["swift build"])
        #expect(try await store.entries(project: fixture.beta).map(\.command) == ["git status"])
        // SHA-256 of "/a" (`printf '/a' | shasum -a 256`), lowercase hex.
        #expect(CommandHistoryFile.fileName(forCanonicalPath: "/a")
            == "6a50dc8584134c7de537c0052ff6d236bf874355e050c90523e0c5ff2a543a28.json")
        let messy = URL(filePath: "/x/y/../z/", directoryHint: .isDirectory)
        #expect(CommandHistoryFile.canonicalPath(of: messy) == "/x/z")
    }
}

import CoreKit
import Foundation
@testable import Kite
import Testing

/// Diff tabs remembered with the file tabs (DIFFRESTORE): their file, side, rename source and repository written in
/// strip order, brought back unloaded once git is available; a session diff is never remembered.
@MainActor
struct EditorDiffTabRestoreTests {
    private typealias Fixture = EditorTabsFixture

    private func stored(_ fixture: Fixture) -> EditorTabsRecord? {
        EditorTabsRecord.record(for: Fixture.project, in: fixture.store.value(for: AppSettings.editorOpenTabs))
    }

    private func service() async -> FakeGitDiffService {
        let service = FakeGitDiffService()
        await service.setResult(.success(DiffSample.oneLine))
        return service
    }

    @Test func aDiffTabIsWrittenInItsPlaceWithItsSide() async throws {
        let fixture = Fixture()
        fixture.tabs.diffService = await service()
        await fixture.open(["a.swift", "b.swift"])
        let key = DiffTabKey(path: GitRepositoryPath("src/a.swift"), side: .staged)
        await fixture.tabs.openDiff(key, url: Fixture.file("a.swift"), repository: Fixture.project, mode: .permanent)
        let record = try #require(stored(fixture))
        #expect(record.tabs.map(\.url.lastPathComponent) == ["a.swift", "b.swift", "a.swift"])
        #expect(record.tabs.map { $0.diff?.side } == [nil, nil, .staged])
        #expect(record.tabs.last?.diff?.repository == Fixture.project)
        #expect(record.activeIndex == 2, "the active diff tab is remembered as active")
    }

    @Test func diffTabsComeBackUnloadedInStripOrderWithTheirKeys() async throws {
        let store = FakeSettingsStore()
        let diffs = await service()
        let first = Fixture(store: store)
        first.tabs.diffService = diffs
        await first.open(["a.swift"])
        let renamed = DiffTabKey(
            path: GitRepositoryPath("src/new.swift"), originalPath: GitRepositoryPath("src/old.swift"), side: .staged
        )
        await first.tabs.openDiff(renamed, url: Fixture.file("b.swift"), repository: Fixture.project, mode: .permanent)
        try await first.tabs.activate(first.tab("a.swift").id)

        let second = Fixture(store: store)
        second.tabs.diffService = diffs
        await second.tabs.restore()
        #expect(second.strip == ["a.swift", "b.swift"])
        let diff = try #require(second.tabs.tabs.last?.diff)
        #expect(diff.key == renamed && diff.key.originalPath == GitRepositoryPath("src/old.swift"))
        #expect(diff.content == .loading, "loads on its first activation, not at launch")
        #expect(second.active == "a.swift" && second.tabs.activeTab?.diff == nil)
    }

    @Test func restoreWaitsForGitWhenDiffTabsWereRemembered() async throws {
        let store = FakeSettingsStore()
        let diffs = await service()
        let first = Fixture(store: store)
        first.tabs.diffService = diffs
        let key = DiffTabKey(path: GitRepositoryPath("src/a.swift"), side: .untracked)
        await first.tabs.openDiff(key, url: Fixture.file("a.swift"), repository: Fixture.project, mode: .permanent)

        let second = Fixture(store: store)
        let asked = CallRecorder<Bool>()
        second.tabs.resolveDiffService = {
            asked.record(true)
            return diffs
        }
        await second.tabs.restore()
        #expect(asked.count == 1)
        #expect(second.tabs.tabs.first?.diff?.key == key)
        #expect(second.tabs.activeTab?.diff != nil)
    }

    @Test func restoreDoesNotWaitForGitWithoutDiffTabs() async {
        let store = FakeSettingsStore()
        let first = Fixture(store: store)
        await first.open(["a.swift"])
        let second = Fixture(store: store)
        let asked = CallRecorder<Bool>()
        second.tabs.resolveDiffService = {
            asked.record(true)
            return nil
        }
        await second.tabs.restore()
        #expect(asked.count == 0)
        #expect(second.strip == ["a.swift"])
    }

    @Test func aSessionDiffIsNotRemembered() async throws {
        let fixture = Fixture()
        fixture.tabs.diffService = await service()
        await fixture.open(["a.swift"])
        let tree = try GitTreeID(hex: String(repeating: "a", count: GitTreeID.sha1Length))
        let key = DiffTabKey(
            path: GitRepositoryPath("src/b.swift"), side: .session(SessionDiffTrees(baseline: tree, current: tree))
        )
        await fixture.tabs.openDiff(key, url: Fixture.file("b.swift"), repository: Fixture.project, mode: .permanent)
        let record = try #require(stored(fixture))
        #expect(record.tabs.map(\.url.lastPathComponent) == ["a.swift"])
        #expect(record.activeIndex == 0, "with the session diff active, the file used last is remembered as active")
    }

    @Test func theRecordKeepsPathBytesThatAreNotUTF8() throws {
        let bytes: [UInt8] = [0x73, 0x72, 0x63, 0x2F, 0xFF, 0x61]
        let key = DiffTabKey(path: GitRepositoryPath(bytes: bytes), side: .conflicted)
        let record = try #require(EditorDiffTabRecord(key: key, repository: Fixture.project))
        let tab = EditorTabRecord(url: Fixture.file("a.swift"), isPreview: true, diff: record)
        let decoded = try JSONDecoder().decode(EditorTabRecord.self, from: JSONEncoder().encode(tab))
        #expect(decoded == tab)
        #expect(decoded.diff?.key.path.bytes == bytes && decoded.diff?.key.side == .conflicted)
    }

    @Test func aFileTabRecordIsWrittenAsBefore() throws {
        let written = try String(
            decoding: JSONEncoder().encode(EditorTabRecord(url: Fixture.file("a.swift"), isPreview: false)),
            as: UTF8.self
        )
        #expect(!written.contains("diff"))
        let older = #"{"url":"file:///project/src/a.swift","isPreview":false}"#
        #expect(try JSONDecoder().decode(EditorTabRecord.self, from: Data(older.utf8)).diff == nil)
    }
}

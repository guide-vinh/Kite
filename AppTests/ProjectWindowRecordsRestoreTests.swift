import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// Launch restore from the stored windows (`AppSettings.projectWindows`, every launch after the first one of 42c):
/// `ProjectPickerViewModel.windowsToRestore()` over real temporary folders (the real `FileManagerFolderValidator`),
/// removed afterwards. Neutral folder names.
@MainActor
final class ProjectWindowRecordsRestoreTests {
    private let root: URL
    private let store = FakeSettingsStore()
    private let validator = FileManagerFolderValidator()

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(
            path: "kite-window-restore-\(UUID().uuidString)", directoryHint: .isDirectory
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

    /// Creates the folder `name` and returns its canonical URL (as the validator gives it).
    private func folder(_ name: String) async throws -> URL {
        let url = root.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        return try await validator.validateDirectory(url)
    }

    /// A folder that was never created.
    private func missing(_ name: String) -> URL {
        root.appending(path: name, directoryHint: .isDirectory)
    }

    /// A symlink `name` to `target` (another spelling of the same folder).
    private func alias(_ name: String, to target: URL) throws -> URL {
        let url = root.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createSymbolicLink(at: url, withDestinationURL: target)
        return url
    }

    private func picker() -> ProjectPickerViewModel {
        ProjectPickerViewModel(
            store: store, picker: FakeFolderPicker(), validator: validator, appName: "KiteTest",
            logger: Logger(subsystem: "kite.tests", category: "ProjectWindowRecordsRestoreTests")
        )
    }

    @Test func severalWindowsComeBackWithTheirProjectsAndActiveOnes() async throws {
        let (north, south, west) = try await (folder("north"), folder("south"), folder("west"))
        let stored = [
            ProjectWindowRecord(projects: [north, south], active: south),
            ProjectWindowRecord(projects: [west]),
        ]
        store.set(stored, for: AppSettings.projectWindows)
        let restored = await picker().windowsToRestore()
        #expect(restored == stored, "same ids, projects and active projects")
        #expect(restored.map(\.active) == [south, west])
        #expect(!store.hasValue(for: AppSettings.openProjects), "nothing changed, nothing is rewritten")
    }

    @Test func theActiveProjectIsMappedToItsCanonicalURL() async throws {
        let (north, south) = try await (folder("north"), folder("south"))
        let northAlias = try alias("north-link", to: north)
        let id = ProjectWindowID()
        store.set(
            [ProjectWindowRecord(id: id, projects: [south, northAlias], active: northAlias)],
            for: AppSettings.projectWindows
        )
        let restored = await picker().windowsToRestore()
        #expect(restored == [ProjectWindowRecord(id: id, projects: [south, north], active: north)])
        #expect(store.value(for: AppSettings.projectWindows) == restored, "rewritten with the canonical URL")
        #expect(store.value(for: AppSettings.openProjects) == [south, north])
    }

    /// The active folder is gone: the window keeps its other projects and shows its first one.
    @Test func aMissingActiveProjectFallsBackToTheFirstProject() async throws {
        let (north, south) = try await (folder("north"), folder("south"))
        let gone = missing("gone")
        let id = ProjectWindowID()
        store.set(
            [ProjectWindowRecord(id: id, projects: [north, gone, south], active: gone)],
            for: AppSettings.projectWindows
        )
        let picker = picker()
        let windows = ProjectWindowsModel(store: store, logger: WorkspaceFixture.logger) {
            await picker.windowsToRestore()
        }
        await windows.restoreIfNeeded()
        #expect(windows.projects(in: id) == [north, south])
        #expect(windows.activeProject(in: id) == north, "the window shows its first project")
        #expect(picker.error == nil, "missing folders are skipped silently")
        #expect(store.value(for: AppSettings.projectWindows)?.first?.active == north)
    }

    @Test func aFolderInTwoWindowsIsKeptOnlyInTheFirst() async throws {
        let (north, south, west) = try await (folder("north"), folder("south"), folder("west"))
        let southAlias = try alias("south-link", to: south)
        let (first, second) = (ProjectWindowID(), ProjectWindowID())
        store.set([
            ProjectWindowRecord(id: first, projects: [north, south], active: north),
            ProjectWindowRecord(id: second, projects: [southAlias, west], active: southAlias),
        ], for: AppSettings.projectWindows)
        let restored = await picker().windowsToRestore()
        #expect(restored == [
            ProjectWindowRecord(id: first, projects: [north, south], active: north),
            ProjectWindowRecord(id: second, projects: [west], active: west),
        ])
        #expect(store.value(for: AppSettings.openProjects) == [north, south, west], "each folder once")
    }

    @Test func aWindowWhoseFoldersAreAllGoneIsDropped() async throws {
        let north = try await folder("north")
        let kept = ProjectWindowID()
        store.set([
            ProjectWindowRecord(projects: [missing("gone-a"), missing("gone-b")]),
            ProjectWindowRecord(id: kept, projects: [north]),
        ], for: AppSettings.projectWindows)
        let restored = await picker().windowsToRestore()
        #expect(restored == [ProjectWindowRecord(id: kept, projects: [north])])
        #expect(store.value(for: AppSettings.projectWindows) == restored)
        #expect(store.value(for: AppSettings.openProjects) == [north])
    }

    /// Stored windows win over the stored open projects (the migration source is not read again).
    @Test func storedWindowsWinOverTheOpenProjects() async throws {
        let (north, south) = try await (folder("north"), folder("south"))
        store.set([north, south], for: AppSettings.openProjects)
        store.set([ProjectWindowRecord(projects: [south])], for: AppSettings.projectWindows)
        #expect(await picker().windowsToRestore().flatMap(\.projects) == [south])
    }
}

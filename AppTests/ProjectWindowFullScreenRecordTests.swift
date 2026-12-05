import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// MAXRESTORE: a project window's macOS full screen is part of its record (`ProjectWindowRecord.isFullScreen`): set
/// when it enters, cleared when the user leaves, kept while the app quits, and carried through the launch restore
/// (`ProjectWindowsModel.addRestored`, `ProjectPickerViewModel.windowsToRestore()`). Neutral folder names.
@MainActor
struct ProjectWindowFullScreenRecordTests {
    private static let north = URL(filePath: "/projects/north", directoryHint: .isDirectory)

    @Test func theFlagRoundTripsAndIsLeftOutWhenOff() throws {
        let full = ProjectWindowRecord(projects: [Self.north], isFullScreen: true)
        let decoded = try JSONDecoder().decode(ProjectWindowRecord.self, from: JSONEncoder().encode(full))
        #expect(decoded == full && decoded.isFullScreen)

        let plain = ProjectWindowRecord(projects: [Self.north])
        let text = try String(decoding: JSONEncoder().encode(plain), as: UTF8.self)
        #expect(!text.contains("isFullScreen"), "records of earlier builds stay byte-identical")
        #expect(try JSONDecoder().decode(ProjectWindowRecord.self, from: Data(text.utf8)) == plain)
    }

    @Test func aRecordOfAnEarlierBuildReadsAsNotFullScreen() throws {
        let id = ProjectWindowID()
        let earlier = ProjectWindowRecord(id: id, projects: [Self.north])
        let json = try String(decoding: JSONEncoder().encode(earlier), as: UTF8.self) // No isFullScreen key.
        let record = try JSONDecoder().decode(ProjectWindowRecord.self, from: Data(json.utf8))
        #expect(record.id == id && !record.isFullScreen)
    }

    @Test func enteringAndLeavingIsPersistedButNotWhileQuitting() {
        let store = FakeSettingsStore()
        let windows = ProjectWindowsModel(store: store, logger: WorkspaceFixture.logger)
        let id = windows.makeWindow(with: Self.north)

        windows.setFullScreen(true, in: id)
        #expect(store.value(for: AppSettings.projectWindows)?.first?.isFullScreen == true)
        windows.setFullScreen(false, in: id)
        #expect(store.value(for: AppSettings.projectWindows)?.first?.isFullScreen == false, "the user left it")

        windows.setFullScreen(true, in: id)
        windows.prepareForTermination()
        windows.setFullScreen(false, in: id) // A window leaving full screen as the app quits.
        #expect(store.value(for: AppSettings.projectWindows)?.first?.isFullScreen == true, "kept for the relaunch")
    }

    @Test func theLaunchRestoreKeepsTheFlag() async {
        let id = ProjectWindowID()
        let stored = ProjectWindowRecord(id: id, projects: [Self.north], isFullScreen: true)
        let windows = ProjectWindowsModel(store: FakeSettingsStore(), logger: WorkspaceFixture.logger) { [stored] }
        await windows.restoreIfNeeded()
        #expect(windows.record(for: id)?.isFullScreen == true)
    }

    @Test func thePickersRestoreKeepsTheFlag() async throws {
        let root = FileManager.default.temporaryDirectory.appending(
            path: "kite-fullscreen-restore-\(UUID().uuidString)", directoryHint: .isDirectory
        )
        let folder = root.appending(path: "north", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer {
            do {
                try FileManager.default.removeItem(at: root)
            } catch {
                Issue.record("Could not remove temp dir: \(error)")
            }
        }
        let validator = FileManagerFolderValidator()
        let canonical = try await validator.validateDirectory(folder)
        let store = FakeSettingsStore()
        store.set([ProjectWindowRecord(projects: [canonical], isFullScreen: true)], for: AppSettings.projectWindows)
        let picker = ProjectPickerViewModel(
            store: store, picker: FakeFolderPicker(), validator: validator, appName: "KiteTest",
            logger: Logger(subsystem: "kite.tests", category: "ProjectWindowFullScreenRecordTests")
        )
        let restored = await picker.windowsToRestore()
        #expect(restored.map(\.isFullScreen) == [true])
    }
}

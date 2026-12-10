import Foundation
@testable import Kite
import os
import Testing

/// `ProjectWindowsModel` (brief 42c): which window holds which projects and its active one, one window per project,
/// the current window, the window claims and the persisted records.
@MainActor
struct ProjectWindowsModelTests {
    private let store = FakeSettingsStore()
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow
    private let lantern = ProjectWindowsFixture.lantern

    private func model() -> ProjectWindowsModel {
        ProjectWindowsModel(store: store, logger: WorkspaceFixture.logger)
    }

    @Test func addingAProjectAppendsItAndMakesItActive() {
        let windows = model()
        let id = windows.makeWindow(with: harbor)
        windows.add(meadow, to: id)
        #expect(windows.projects(in: id) == [harbor, meadow])
        #expect(windows.activeProject(in: id) == meadow)
        windows.activate(harbor, in: id)
        #expect(windows.activeProject(in: id) == harbor)
    }

    @Test func aProjectIsInOneWindowOnly() {
        let windows = model()
        let first = windows.makeWindow(with: harbor)
        windows.add(meadow, to: first)
        let second = windows.makeWindow(with: meadow)
        #expect(windows.projects(in: first) == [harbor])
        #expect(windows.activeProject(in: first) == harbor, "the next project became active")
        #expect(windows.window(containing: meadow) == second)
        windows.add(harbor, to: second)
        #expect(windows.record(for: first) == nil, "a planned window left empty is forgotten")
        #expect(windows.projects(in: second) == [meadow, harbor])
    }

    @Test func activatingAProjectOfAnotherWindowChangesNothing() {
        let windows = model()
        let first = windows.makeWindow(with: harbor)
        _ = windows.makeWindow(with: meadow)
        windows.activate(meadow, in: first)
        #expect(windows.activeProject(in: first) == harbor)
    }

    @Test func removingTheActiveProjectShowsTheNextOneElseThePrevious() {
        let windows = model()
        let id = windows.makeWindow(with: harbor)
        _ = windows.claim(id, token: UUID())
        windows.add(meadow, to: id)
        windows.add(lantern, to: id)
        windows.activate(meadow, in: id)
        #expect(windows.removeProject(meadow) == id)
        #expect(windows.activeProject(in: id) == lantern)
        windows.removeProject(lantern)
        #expect(windows.activeProject(in: id) == harbor)
        windows.removeProject(harbor)
        #expect(windows.projects(in: id).isEmpty)
        #expect(windows.record(for: id) != nil, "a window with a view keeps its record until it closes")
    }

    @Test func claimsRefuseADuplicateViewAndAnUnknownWindow() {
        let windows = model()
        let id = windows.makeWindow(with: harbor)
        let token = UUID()
        #expect(windows.claim(id, token: token))
        #expect(windows.claim(id, token: token), "the same view may claim again")
        #expect(!windows.claim(id, token: UUID()), "a second view for the same window closes")
        #expect(!windows.claim(ProjectWindowID(), token: UUID()), "a window without a record closes")
    }

    @Test func theCurrentWindowIsTheLastKeyWindowWithAView() {
        let windows = model()
        let first = windows.makeWindow(with: harbor)
        let second = windows.makeWindow(with: meadow)
        #expect(windows.currentWindow == nil, "planned windows without a view do not count")
        let firstToken = UUID()
        _ = windows.claim(first, token: firstToken)
        _ = windows.claim(second, token: UUID())
        windows.windowBecameKey(second)
        #expect(windows.currentWindow == second)
        windows.windowBecameKey(first)
        #expect(windows.currentWindow == first)
        #expect(windows.windowClosed(first, token: firstToken) == [harbor])
        #expect(windows.currentWindow == second)
    }

    @Test func aDuplicateViewClosingLeavesTheWindowAlone() {
        let windows = model()
        let id = windows.makeWindow(with: harbor)
        _ = windows.claim(id, token: UUID())
        #expect(windows.windowClosed(id, token: UUID()) == [])
        #expect(windows.projects(in: id) == [harbor])
    }

    @Test func everyChangeIsPersisted() {
        let windows = model()
        let id = windows.makeWindow(with: harbor)
        let token = UUID()
        _ = windows.claim(id, token: token)
        #expect(store.value(for: AppSettings.projectWindows) == [ProjectWindowRecord(id: id, projects: [harbor])])
        windows.add(meadow, to: id)
        #expect(store.value(for: AppSettings.projectWindows)?.first?.projects == [harbor, meadow])
        #expect(store.value(for: AppSettings.projectWindows)?.first?.active == meadow)
        windows.activate(harbor, in: id)
        #expect(store.value(for: AppSettings.projectWindows)?.first?.active == harbor)
        windows.removeProject(meadow)
        #expect(store.value(for: AppSettings.projectWindows)?.first?.projects == [harbor])
        windows.windowClosed(id, token: token)
        #expect(store.value(for: AppSettings.projectWindows) == [])
    }

    @Test func quittingKeepsTheRecordsForTheNextLaunch() {
        let windows = model()
        let id = windows.makeWindow(with: harbor)
        let token = UUID()
        _ = windows.claim(id, token: token)
        windows.prepareForTermination()
        windows.windowClosed(id, token: token)
        #expect(store.value(for: AppSettings.projectWindows)?.first?.projects == [harbor])
    }

    @Test func windowsFollowTheRailOrder() {
        let windows = model()
        let id = windows.makeWindow(with: harbor)
        windows.add(meadow, to: id)
        windows.add(lantern, to: id)
        windows.reorder(by: [lantern, harbor, meadow])
        #expect(windows.projects(in: id) == [lantern, harbor, meadow])
        #expect(store.value(for: AppSettings.projectWindows)?.first?.projects == [lantern, harbor, meadow])
    }

    @Test func restoreRunsOnceAndSkipsKnownWindowsAndProjects() async {
        let loads = OSAllocatedUnfairLock(initialState: 0)
        let restoredID = ProjectWindowID()
        let (harbor, meadow, lantern) = (harbor, meadow, lantern)
        let windows = ProjectWindowsModel(store: store, logger: WorkspaceFixture.logger) {
            loads.withLock { $0 += 1 }
            return [ProjectWindowRecord(id: restoredID, projects: [harbor, meadow, lantern], active: meadow)]
        }
        let dropped = windows.makeWindow(with: lantern) // A Dock open that arrived first.
        async let first: Void = windows.restoreIfNeeded()
        async let second: Void = windows.restoreIfNeeded()
        _ = await (first, second)
        await windows.restoreIfNeeded()
        #expect(loads.withLock { $0 } == 1)
        #expect(windows.projects(in: restoredID) == [harbor, meadow], "lantern stays in the window it is in")
        #expect(windows.activeProject(in: restoredID) == meadow)
        #expect(windows.windowsWithoutView == [dropped, restoredID])
        _ = windows.claim(restoredID, token: UUID())
        #expect(windows.windowsWithoutView == [dropped])
    }

    @Test func migrationMakesOneWindowWithTheLastOpenedProjectActive() {
        let record = ProjectWindowRecord.migrated(openProjects: [harbor, meadow, lantern], lastOpened: meadow)
        #expect(record?.projects == [harbor, meadow, lantern])
        #expect(record?.active == meadow)
        #expect(ProjectWindowRecord.migrated(openProjects: [harbor], lastOpened: lantern)?.active == harbor)
        #expect(ProjectWindowRecord.migrated(openProjects: [], lastOpened: harbor) == nil)
    }

    @Test func quittingStoresTheWindowThatWasKeyLastLast() {
        let windows = model()
        let first = windows.makeWindow(with: harbor)
        let second = windows.makeWindow(with: meadow)
        let planned = windows.makeWindow(with: lantern) // No view yet: it keeps its place before the shown windows.
        _ = windows.claim(first, token: UUID())
        _ = windows.claim(second, token: UUID())
        windows.windowBecameKey(second)
        windows.windowBecameKey(first)
        windows.prepareForTermination()
        #expect(store.value(for: AppSettings.projectWindows)?.map(\.id) == [planned, second, first])
        windows.windowBecameKey(second)
        windows.prepareForTermination()
        #expect(store.value(for: AppSettings.projectWindows)?.map(\.id) == [planned, second, first], "written once")
    }
}

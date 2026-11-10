import CoreKit
import Foundation
@testable import Kite
import Testing

/// A folder from the Dock or `open -a` at a cold launch (step 42 verify finding 11): it waits for the launch restore,
/// then joins the restored window under "Open projects in: current window" instead of getting a window of its own.
@MainActor
struct SystemFolderOpenerTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow
    private let lantern = ProjectWindowsFixture.lantern

    /// Holds the launch restore until `finish()`.
    @MainActor
    final class RestoreGate {
        private var waiters: [CheckedContinuation<Void, Never>] = []
        private var isOpen = false
        private(set) var loads = 0

        func wait() async {
            loads += 1
            guard !isOpen else {
                return
            }
            await withCheckedContinuation { waiters.append($0) }
        }

        func finish() {
            isOpen = true
            waiters.forEach { $0.resume() }
            waiters = []
        }
    }

    private func opener(_ fixture: ProjectWindowsFixture) -> SystemFolderOpener {
        SystemFolderOpener(
            windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces, router: fixture.router
        )
    }

    @Test func aFolderArrivingBeforeTheRestoreJoinsTheRestoredWindow() async throws {
        let gate = RestoreGate()
        let restoredID = ProjectWindowID()
        let (harbor, meadow) = (harbor, meadow)
        let fixture = ProjectWindowsFixture(target: .currentWindow) {
            await gate.wait()
            return [ProjectWindowRecord(id: restoredID, projects: [harbor, meadow], active: meadow)]
        }
        let opened = ProjectWindowsFixture.Fronted()
        fixture.router.windowOpener = { opened.record($0) }
        let open = Task { await opener(fixture).open([lantern]) }
        #expect(await Poll.until { gate.loads == 1 }, "the open started the restore and waits for it")
        try await Task.sleep(for: Poll.interval * 4)
        #expect(fixture.windows.records.isEmpty, "nothing is placed before the restore finished")

        gate.finish()
        await open.value
        #expect(fixture.windows.records.map(\.id) == [restoredID], "no window of its own")
        #expect(fixture.windows.projects(in: restoredID) == [harbor, meadow, lantern])
        #expect(fixture.windows.activeProject(in: restoredID) == lantern)
        #expect(opened.ids == [restoredID], "the restored window is opened (its view is not there yet)")
        fixture.close()
    }

    /// Once a restored window has its view and is key, it is simply the current window.
    @Test func aFolderAfterTheRestoreJoinsTheCurrentWindow() async {
        let restoredID = ProjectWindowID()
        let harbor = harbor
        let fixture = ProjectWindowsFixture(target: .currentWindow) {
            [ProjectWindowRecord(id: restoredID, projects: [harbor])]
        }
        await fixture.windows.restoreIfNeeded()
        _ = fixture.windows.claim(restoredID, token: UUID())
        fixture.windows.windowBecameKey(restoredID)
        await opener(fixture).open([meadow])
        #expect(fixture.windows.projects(in: restoredID) == [harbor, meadow])
        #expect(fixture.fronted.ids == [restoredID])
        fixture.close()
    }

    /// "Open projects in: new window" keeps a window of its own, also at a cold launch.
    @Test func newWindowSettingStillOpensItsOwnWindow() async {
        let restoredID = ProjectWindowID()
        let harbor = harbor
        let fixture = ProjectWindowsFixture(target: .newWindow) {
            [ProjectWindowRecord(id: restoredID, projects: [harbor])]
        }
        await opener(fixture).open([meadow])
        #expect(fixture.windows.records.count == 2)
        #expect(fixture.windows.projects(in: restoredID) == [harbor])
        #expect(fixture.windows.window(containing: meadow) != restoredID)
        fixture.close()
    }
}

import Foundation
@testable import Kite
import Testing

/// `ProjectWindowRouter.place(_:)`, the one choke point every open goes through (brief 42c): the current window with
/// "current window", a window of its own with "new window", and a project that is already open only switches.
@MainActor
struct ProjectWindowRouterTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow
    private let lantern = ProjectWindowsFixture.lantern

    @Test func theDefaultIsTheCurrentWindow() {
        #expect(AppSettings.projectOpenTarget.defaultValue == .currentWindow)
    }

    @Test func withCurrentWindowTheProjectJoinsTheKeyWindowAndBecomesActive() {
        let fixture = ProjectWindowsFixture(target: .currentWindow)
        let other = fixture.window([lantern])
        let current = fixture.window([harbor])
        fixture.windows.windowBecameKey(current)
        #expect(fixture.router.place(meadow) == .shown(current))
        #expect(fixture.windows.projects(in: current) == [harbor, meadow])
        #expect(fixture.windows.activeProject(in: current) == meadow)
        #expect(fixture.windows.projects(in: other) == [lantern])
        #expect(fixture.fronted.ids == [current])
        #expect(fixture.windows.records.count == 2, "no new window")
    }

    @Test func withNewWindowTheProjectGetsAWindowOfItsOwn() {
        let fixture = ProjectWindowsFixture(target: .newWindow)
        let current = fixture.window([harbor])
        fixture.windows.windowBecameKey(current)
        let placement = fixture.router.place(meadow)
        #expect(placement != .shown(current))
        guard case let .openWindow(id) = placement else {
            Issue.record("expected a window to open")
            return
        }
        #expect(fixture.windows.projects(in: id) == [meadow])
        #expect(fixture.windows.projects(in: current) == [harbor])
        #expect(fixture.fronted.ids.isEmpty)
    }

    @Test func withoutAProjectWindowTheFirstOpenGetsAWindow() {
        let fixture = ProjectWindowsFixture(target: .currentWindow)
        guard case let .openWindow(id) = fixture.router.place(harbor) else {
            Issue.record("expected a window to open (Welcome only)")
            return
        }
        #expect(fixture.windows.projects(in: id) == [harbor])
    }

    @Test(arguments: [ProjectOpenTarget.currentWindow, .newWindow])
    func aProjectInThisWindowOnlySwitches(target: ProjectOpenTarget) {
        let fixture = ProjectWindowsFixture(target: target)
        let id = fixture.window([harbor, meadow])
        fixture.windows.windowBecameKey(id)
        #expect(fixture.router.place(harbor) == .shown(id))
        #expect(fixture.windows.activeProject(in: id) == harbor)
        #expect(fixture.windows.projects(in: id) == [harbor, meadow], "no duplicate")
        #expect(fixture.windows.records.count == 1)
    }

    @Test(arguments: [ProjectOpenTarget.currentWindow, .newWindow])
    func aProjectInAnotherWindowBringsThatWindowForward(target: ProjectOpenTarget) {
        let fixture = ProjectWindowsFixture(target: target)
        let other = fixture.window([lantern, meadow])
        let current = fixture.window([harbor])
        fixture.windows.windowBecameKey(current)
        #expect(fixture.router.place(lantern) == .shown(other))
        #expect(fixture.windows.activeProject(in: other) == lantern)
        #expect(fixture.windows.projects(in: current) == [harbor])
        #expect(fixture.fronted.ids == [other])
    }

    /// A restored window whose view has not appeared yet is opened, not duplicated.
    @Test func aProjectInAWindowWithoutAViewOpensThatWindow() {
        let fixture = ProjectWindowsFixture(target: .newWindow)
        let planned = fixture.windows.makeWindow(with: harbor)
        #expect(fixture.router.place(harbor) == .openWindow(planned))
        #expect(fixture.windows.records.count == 1)
    }

    /// The Dock and `open -a` have no view: a window to open goes to the installed opener.
    @Test func opensFromTheSystemUseTheInstalledOpener() {
        let fixture = ProjectWindowsFixture(target: .currentWindow)
        let recorder = ProjectWindowsFixture.Fronted()
        fixture.router.windowOpener = { recorder.record($0) }
        fixture.router.placeFromSystem(harbor)
        #expect(recorder.ids.count == 1)
        #expect(recorder.ids.first.map(fixture.windows.projects(in:)) == [harbor])
        let id = fixture.window([meadow])
        fixture.windows.windowBecameKey(id)
        fixture.router.placeFromSystem(lantern)
        #expect(recorder.ids.count == 1, "joined the current window")
        #expect(fixture.windows.projects(in: id) == [meadow, lantern])
    }
}

import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Step 50 W4 interaction pass, in the real `ProjectWindowView` holding two projects (fakes only): one click on a
/// notification for meadow's second tab, while harbor is shown and meadow's
/// Terminal tool window hidden, shows meadow, selects that tab and puts the keyboard in its terminal view.
@MainActor
@Suite(.serialized)
struct TerminalNotificationClickHostedTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow

    @Test func oneClickLandsOnTheTabWithTheKeyboardInItsTerminal() async throws {
        let views = [FocusableView(), FocusableView(), FocusableView()]
        let sessions = [
            FakeTerminalSession(title: "meadow-1", view: views[0]), .init(title: "meadow-2", view: views[1]),
            .init(title: "harbor", view: views[2]),
        ]
        let fixture = ProjectWindowsFixture(sessions: sessions)
        let id = fixture.windows.makeWindow(with: meadow)
        let window = SnapshotRenderer.window(
            with: ZStack {
                ProjectWindowView(
                    windowID: id,
                    windows: fixture.windows,
                    picker: fixture.picker,
                    workspaces: fixture.workspaces
                )
            },
            appearance: .aqua
        )
        #expect(await Poll.until { fixture.workspace(meadow)?.terminal.tabs.count == 1 })
        let meadowWorkspace = try #require(fixture.workspace(meadow))
        meadowWorkspace.terminal.newTab()
        #expect(await Poll.until { window.firstResponder === views[1] })
        try meadowWorkspace.terminal.select(id: #require(meadowWorkspace.terminal.tabs.first).id)
        let target = try #require(meadowWorkspace.terminal.tabs.last)
        meadowWorkspace.toolWindows.hide(.terminal)
        fixture.windows.add(harbor, to: id) // Harbor shown now.
        #expect(await Poll.until { window.title.contains("harbor") })
        #expect(await Poll.until { window.firstResponder !== views[1] }, "meadow's tab does not have the keyboard")

        let router = TerminalNotificationRouter(
            windows: fixture.windows, workspaces: fixture.workspaces, bringForward: { _ in }, activateApp: {}
        )
        router.open(TerminalNotificationTarget(project: meadow, tab: target.id))
        #expect(await Poll.until { window.title.contains("meadow") }, "meadow is shown")
        #expect(meadowWorkspace.terminal.selectedTabID == target.id)
        #expect(await Poll.until { window.firstResponder === views[1] }, "the keyboard is in the tab's terminal")
        try await Task.sleep(for: SnapshotRenderer.settleTime) // Room for a late focus restore that must not win.
        #expect(window.firstResponder === views[1])
        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty })
    }
}

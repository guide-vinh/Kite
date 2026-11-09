import AppKit
import CoreKit
@testable import Kite
import Testing

/// How ⌘W's `isProjectWindowFront` is read: only the workspace's own key window with no card over it counts, so a tab
/// is never closed behind Settings, a sheet, a popover or a card.
@MainActor
struct CloseCommandFrontWindowTests {
    private let project = NSWindow()
    private let other = NSWindow()

    private func workspace() -> WorkspaceViewModel {
        let root = URL(filePath: "/Developer/Front", directoryHint: .isDirectory)
        let workspace = WorkspaceFixture().makeWorkspace(project: root)
        workspace.hostsWindow = { [project] in $0 == ObjectIdentifier(project) }
        return workspace
    }

    @Test func itsOwnKeyWindowIsFront() {
        #expect(workspace().isFrontForCloseCommand(keyWindow: ObjectIdentifier(project)))
    }

    /// Settings, a sheet, an alert or a popover: each is a key window that is not the project window.
    @Test func anotherKeyWindowIsNotFront() {
        #expect(!workspace().isFrontForCloseCommand(keyWindow: ObjectIdentifier(other)))
    }

    @Test func noKeyWindowIsNotFront() {
        #expect(!workspace().isFrontForCloseCommand(keyWindow: nil))
    }

    @Test func aWorkspaceWithoutItsWindowIsNotFront() {
        let root = URL(filePath: "/Developer/Front", directoryHint: .isDirectory)
        let workspace = WorkspaceFixture().makeWorkspace(project: root)
        #expect(!workspace.isFrontForCloseCommand(keyWindow: ObjectIdentifier(project)))
    }

    @Test func aCardOverTheWindowIsNotFront() {
        let workspace = workspace()
        workspace.isProjectSwitcherPresented = { true }
        #expect(workspace.hasOpenCard)
        #expect(!workspace.isFrontForCloseCommand(keyWindow: ObjectIdentifier(project)))
    }
}

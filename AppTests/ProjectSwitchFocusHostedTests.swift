import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// UX1-02 in the real `ProjectWindowView` holding two projects (fakes only): the part of harbor that had the keyboard
/// gets it back after a switch to meadow and back, and harbor's terminal never takes it first; meadow's views never
/// keep it while harbor is shown, and a hidden project's terminal never takes it. Before the fix harbor's rebuilt
/// terminal became first responder after every switch.
@MainActor
@Suite(.serialized)
struct ProjectSwitchFocusHostedTests {
    /// Every first responder the window had, in order (KVO on `NSWindow.firstResponder`).
    @MainActor
    final class ResponderLog {
        private(set) var responders: [NSResponder] = []
        private var observation: NSKeyValueObservation?

        init(_ window: NSWindow) {
            observation = window.observe(\.firstResponder, options: [.new]) { [weak self] window, _ in
                MainActor.assumeIsolated {
                    if let responder = window.firstResponder {
                        self?.responders.append(responder)
                    }
                }
            }
        }

        func clear() {
            responders = []
        }
    }

    private struct Hosted {
        let fixture: ProjectWindowsFixture
        let id: ProjectWindowID
        let window: NSWindow
        let harbor: WorkspaceViewModel
        let harborTerminal: NSView
        let meadowTerminal: NSView
    }

    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow

    /// Harbor (shown) with a file open and Files, the editor and the terminal on screen; meadow hidden.
    private func hosted() async throws -> Hosted {
        let views = [FocusableView(), FocusableView()]
        let sessions = [FakeTerminalSession(title: "harbor", view: views[0]), .init(title: "meadow", view: views[1])]
        let fixture = ProjectWindowsFixture(sessions: sessions)
        let file = harbor.appending(path: "notes.md", directoryHint: .notDirectory)
        fixture.workspace.textFiles.setText("# Notes\n", at: file, fingerprint: FakeTextFileService.fingerprint(8))
        await fixture.workspace.lister.setChildren([FileNodeFactory.file("notes.md", in: harbor)], of: harbor)
        let id = fixture.windows.makeWindow(with: meadow)
        fixture.windows.add(harbor, to: id) // Harbor active first.
        let view = ProjectWindowView(
            windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
        )
        let window = SnapshotRenderer.window(with: ZStack { view }, appearance: .aqua)
        #expect(await Poll.until { fixture.workspace(harbor)?.terminal.tabs.count == 1 })
        let workspace = try #require(fixture.workspace(harbor))
        await workspace.editorTabs.open(file, mode: .permanent)
        #expect(await Poll.until { editorTextView(in: window) != nil })
        #expect(await Poll.until { window.firstResponder === views[0] }, "the first tab took the keyboard")
        return Hosted(
            fixture: fixture, id: id, window: window, harbor: workspace, harborTerminal: views[0],
            meadowTerminal: views[1]
        )
    }

    private func editorTextView(in window: NSWindow) -> NSTextView? {
        window.contentView.flatMap(HostedEditor.firstTextView(in:))
    }

    /// Meadow, then harbor again.
    private func switchAwayAndBack(_ hosted: Hosted) async {
        hosted.fixture.windows.activate(meadow, in: hosted.id)
        #expect(await Poll.until { hosted.window.title.contains("meadow") }, "meadow is shown")
        #expect(await Poll.until { hosted.window.firstResponder === hosted.meadowTerminal }, "meadow's first tab")
        hosted.fixture.windows.activate(harbor, in: hosted.id)
        #expect(await Poll.until { hosted.window.title.contains("harbor") }, "harbor is shown again")
    }

    private func close(_ hosted: Hosted) async {
        hosted.window.close()
        #expect(await Poll.until { hosted.fixture.workspaces.isEmpty })
    }

    @Test func theEditorGetsTheKeyboardBackAndTheTerminalNeverTakesIt() async throws {
        let hosted = try await hosted()
        hosted.harbor.editorTabs.focusActiveEditor()
        #expect(await Poll.until { hosted.window.firstResponder === editorTextView(in: hosted.window) })
        #expect(await Poll.until { hosted.harbor.focusMemory.owner == .editor })
        let log = ResponderLog(hosted.window)

        await switchAwayAndBack(hosted)
        #expect(await Poll.until {
            let editor = editorTextView(in: hosted.window)
            return editor != nil && hosted.window.firstResponder === editor
        }, "harbor's editor has the keyboard")
        try await Task.sleep(for: SnapshotRenderer.settleTime) // Room for a late terminal self-focus.
        #expect(hosted.window.firstResponder === editorTextView(in: hosted.window))
        #expect(!log.responders.contains { $0 === hosted.harborTerminal }, "harbor's terminal never took it")
        await close(hosted)
    }

    @Test func theFileTreeGetsTheKeyboardBack() async throws {
        let hosted = try await hosted()
        hosted.harbor.toggleToolWindow(.files)
        #expect(await Poll.until { hosted.window.firstResponder is NSTableView })
        #expect(await Poll.until { hosted.harbor.focusMemory.owner == .toolWindow(.files) })
        let log = ResponderLog(hosted.window)

        await switchAwayAndBack(hosted)
        #expect(await Poll.until { hosted.window.firstResponder is NSTableView }, "the tree has the keyboard")
        #expect(hosted.harbor.toolWindows.focusedToolWindow == .files)
        #expect(!log.responders.contains { $0 === hosted.harborTerminal }, "harbor's terminal never took it")
        await close(hosted)
    }

    /// The owner is gone: Files was hidden while meadow was shown, so the fallback (the editor) takes the keyboard.
    @Test func aHiddenOwnerFallsBackToTheEditor() async throws {
        let hosted = try await hosted()
        hosted.harbor.toggleToolWindow(.files)
        #expect(await Poll.until { hosted.harbor.focusMemory.owner == .toolWindow(.files) })
        hosted.fixture.windows.activate(meadow, in: hosted.id)
        #expect(await Poll.until { hosted.window.title.contains("meadow") }, "meadow is shown")
        hosted.harbor.toolWindows.hide(.files)
        hosted.fixture.windows.activate(harbor, in: hosted.id)
        #expect(await Poll.until { hosted.window.title.contains("harbor") }, "harbor is shown again")
        #expect(await Poll.until {
            let editor = editorTextView(in: hosted.window)
            return editor != nil && hosted.window.firstResponder === editor
        }, "the fallback: harbor's editor")
        await close(hosted)
    }

    /// The terminal had the keyboard: it gets it back.
    @Test func theTerminalGetsTheKeyboardBack() async throws {
        let hosted = try await hosted()
        #expect(await Poll.until { hosted.harbor.focusMemory.owner == .toolWindow(.terminal) })
        await switchAwayAndBack(hosted)
        #expect(await Poll.until { hosted.window.firstResponder === hosted.harborTerminal })
        await close(hosted)
    }

    /// Harbor's views stay in the window while meadow is shown: harbor's restarted terminal session (a tab whose view
    /// changes) does not take the keyboard from meadow.
    @Test func aHiddenProjectsTerminalNeverTakesTheKeyboard() async throws {
        let hosted = try await hosted()
        hosted.fixture.windows.activate(meadow, in: hosted.id)
        #expect(await Poll.until { hosted.window.firstResponder === hosted.meadowTerminal }, "meadow's first tab")
        let log = ResponderLog(hosted.window)
        let restarted = FocusableView()
        hosted.fixture.sessionProvider.queued = [FakeTerminalSession(title: "harbor", view: restarted)]
        let tab = try #require(hosted.harbor.terminal.selectedTab)
        hosted.harbor.terminal.restart(id: tab.id)
        #expect(await Poll.until { restarted.window != nil }, "harbor's new session view is in the window")
        try await Task.sleep(for: SnapshotRenderer.settleTime) // Room for a self-focus that must not happen.
        #expect(hosted.window.firstResponder === hosted.meadowTerminal)
        #expect(!log.responders.contains { $0 === restarted })
        await close(hosted)
    }
}

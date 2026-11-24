import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// The real `ProjectWindowView` holding harbor (shown, a file open, its first terminal tab focused) and meadow (shown
/// once, then hidden again), wired to fakes only; with the switch, click and key helpers the review-A hosted tests
/// share (`ProjectSwitchHiddenFocusHostedTests`, `EditorInfoPanelProjectTests`).
@MainActor
struct TwoProjectWindow {
    static let harbor = ProjectWindowsFixture.harbor
    static let meadow = ProjectWindowsFixture.meadow
    /// How long the synthetic mouse button stays down.
    private static let pressDuration: TimeInterval = 0.05
    /// Harbor's open file.
    private static let note = "# Notes\n"

    let fixture: ProjectWindowsFixture
    let id: ProjectWindowID
    let window: NSWindow
    let harbor: WorkspaceViewModel
    let harborTerminal: NSView
    let meadowTerminal: NSView

    /// `gitResult`: what both projects' git status returns; `switcher`: the app-wide project switcher the window can
    /// show (none by default).
    static func make(
        gitResult: Result<GitRepositoryStatus, GitError> = .failure(.notARepository),
        switcher: ProjectSwitcherViewModel? = nil
    ) async throws -> TwoProjectWindow {
        let views = [FocusableView(), FocusableView()]
        let sessions = [FakeTerminalSession(title: "harbor", view: views[0]), .init(title: "meadow", view: views[1])]
        let file = harbor.appending(path: "notes.md", directoryHint: .notDirectory)
        let info = FileInfo(url: file, isDirectory: false, size: Int64(note.utf8.count), modificationDate: nil)
        let fixture = ProjectWindowsFixture(
            sessions: sessions, gitResult: gitResult, fileInfo: FakeFileInfoProvider(infos: [file: info])
        )
        fixture.workspace.textFiles.setText(note, at: file, fingerprint: FakeTextFileService.fingerprint(8))
        await fixture.workspace.lister.setChildren([FileNodeFactory.file("notes.md", in: harbor)], of: harbor)
        let id = fixture.windows.makeWindow(with: meadow)
        fixture.windows.add(harbor, to: id) // Harbor active first.
        var view = ProjectWindowView(
            windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
        )
        view.projectSwitcher = switcher
        let window = SnapshotRenderer.window(with: ZStack { view }, appearance: .aqua)
        window.orderFront(nil)
        #expect(await Poll.until { fixture.workspace(harbor)?.terminal.tabs.count == 1 })
        let workspace = try #require(fixture.workspace(harbor))
        await workspace.editorTabs.open(file, mode: .permanent)
        #expect(await Poll.until { window.contentView.flatMap(HostedEditor.firstTextView(in:)) != nil })
        #expect(await Poll.until { window.firstResponder === views[0] }, "the first tab took the keyboard")
        let hosted = TwoProjectWindow(
            fixture: fixture, id: id, window: window, harbor: workspace, harborTerminal: views[0],
            meadowTerminal: views[1]
        )
        await hosted.showMeadow()
        await hosted.showHarbor()
        return hosted
    }

    /// Meadow shown; the first time its first tab takes the keyboard.
    func showMeadow() async {
        fixture.windows.activate(Self.meadow, in: id)
        #expect(await Poll.until { window.title.contains("meadow") }, "meadow is shown")
    }

    func showHarbor() async {
        fixture.windows.activate(Self.harbor, in: id)
        #expect(await Poll.until { window.title.contains("harbor") }, "harbor is shown")
    }

    /// The first view of type `T` in the window that is not in a hidden project.
    func shownView<T: NSView>(of _: T.Type) -> T? {
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let match = view as? T, !match.isHiddenOrHasHiddenAncestor {
                return match
            }
            pending.append(contentsOf: view.subviews)
        }
        return nil
    }

    /// The card field (`FocusOnAppearTextField`) whose field editor, or which itself, has the keyboard, if any.
    var focusedCardField: FocusOnAppearTextField? {
        focusedTextField as? FocusOnAppearTextField
    }

    /// The text field (a card's, or Find in Files' `FindPopupNativeField`) whose field editor, or which itself, has
    /// the keyboard, if any.
    var focusedTextField: NSTextField? {
        guard let responder = window.firstResponder else {
            return nil
        }
        if let field = responder as? NSTextField {
            return field
        }
        guard let editor = responder as? NSTextView, editor.isFieldEditor else {
            return nil
        }
        return (editor.delegate as AnyObject?) as? NSTextField
    }

    /// One click (as `EditorInfoPanelTests`): the mouse-up queued first, the mouse-down through `NSApp.sendEvent`
    /// (the path the app's local monitors see), then a settle.
    func click(at point: NSPoint) async throws {
        let pressed = ProcessInfo.processInfo.systemUptime
        for type in [NSEvent.EventType.leftMouseUp, .leftMouseDown] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [],
                timestamp: type == .leftMouseUp ? pressed + Self.pressDuration : pressed,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            ))
            if type == .leftMouseUp {
                window.postEvent(event, atStart: false)
            } else {
                NSApp.sendEvent(event)
            }
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
    }

    /// Esc as a key-down through `NSApp.sendEvent`, in `target` (this window by default).
    func pressEscape(in target: NSWindow? = nil) async throws {
        let escape = "\u{1b}"
        let event = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: (target ?? window).windowNumber, context: nil, characters: escape,
            charactersIgnoringModifiers: escape, isARepeat: false, keyCode: 0
        ))
        NSApp.sendEvent(event)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
    }

    func close() async {
        window.close()
        #expect(await Poll.until { fixture.workspaces.isEmpty })
    }
}

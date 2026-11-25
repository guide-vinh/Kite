import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import SwiftUI
import Testing

/// A real project window (harbor, its terminal a `FocusableView`) with the app's worktree actions over a fake
/// worktree service whose new worktree is lantern (a folder the fixture's picker accepts), for G5's hosted tests. New
/// projects go to a new window (`ProjectOpenTarget.newWindow`), which the test opens itself (`openLantern()`). Fakes
/// only.
@MainActor
struct WorktreeSheetHost {
    static let harbor = ProjectWindowsFixture.harbor
    static let lantern = ProjectWindowsFixture.lantern

    let fixture: ProjectWindowsFixture
    let service: FakeWorktreeService
    let actions: WorktreeActions
    let window: NSWindow
    let terminal: NSView
    let lanternTerminal: NSView

    static func make() async throws -> WorktreeSheetHost {
        let views = [FocusableView(), FocusableView()]
        let sessions = [FakeTerminalSession(title: "harbor", view: views[0]), .init(title: "lantern", view: views[1])]
        let fixture = ProjectWindowsFixture(target: .newWindow, sessions: sessions)
        let service = FakeWorktreeService(context: .success(context()))
        await service.script(add: .success(GitWorktree(
            path: lantern,
            head: nil,
            branch: "ai-session-1",
            isMain: false
        )))
        let actions = actions(fixture: fixture, service: service)
        let id = fixture.windows.makeWindow(with: harbor)
        let window = SnapshotRenderer.window(
            with: ZStack {
                ProjectWindowView(
                    windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
                )
            }
            .environment(\.worktreeActions, actions),
            appearance: .aqua
        )
        window.makeKeyAndOrderFront(nil)
        #expect(await Poll.until { fixture.workspace(harbor)?.terminal.tabs.count == 1 })
        #expect(await Poll.until { window.firstResponder === views[0] }, "harbor's terminal has the keyboard")
        #expect(await Poll.until { actions.facts.fact(for: harbor) != nil })
        return WorktreeSheetHost(
            fixture: fixture, service: service, actions: actions, window: window, terminal: views[0],
            lanternTerminal: views[1]
        )
    }

    private static func context() -> GitWorktreeContext {
        GitWorktreeContext(
            mainWorktree: harbor, containerFolder: URL(
                filePath: "/Developer/harbor-worktrees",
                directoryHint: .isDirectory
            ),
            currentBranch: "main", isSubmodule: false, isBare: false, existingBranches: ["main"],
            existingFolderNames: [], suggestedBranch: "ai-session-1",
            worktrees: [GitWorktree(path: harbor, head: nil, branch: "main", isMain: true)]
        )
    }

    private static func actions(fixture: ProjectWindowsFixture, service: FakeWorktreeService) -> WorktreeActions {
        let logger = Logger(subsystem: "kite.tests", category: "WorktreeSheetHost")
        let facts = ProjectWorktreeFacts(service: { service }, logger: logger)
        let registry = fixture.workspaces
        let launcher = WorktreeSessionLauncher(.init(
            service: { service }, opener: fixture.picker,
            placeFromSystem: { [router = fixture.router] in _ = router.place($0) },
            startSession: { url in
                guard let terminal = registry.existingWorkspace(for: url)?.terminal else {
                    return false
                }
                Task { await terminal.startAISession() }
                return true
            },
            showNotice: { _, _ in }, worktreesChanged: { _ in }, logger: logger
        ))
        let removal = WorktreeRemovalViewModel(.init(
            service: { service }, closeProject: { _ in true }, report: { _, _ in }, forgetRecent: { _ in },
            worktreesChanged: { _, _ in }, logger: logger
        ))
        registry.onWorkspaceCreated = { url in
            launcher.workspaceCreated(url)
            Task { await facts.refresh(url) }
        }
        return WorktreeActions(facts: facts, launcher: launcher, removal: removal) {
            registry.existingWorkspace(for: $0)?.errors
        }
    }

    /// Opens the sheet from harbor's window, as the menu item does, and waits until it is up.
    func openSheet() async throws -> NSWindow {
        let workspace = try #require(fixture.workspace(Self.harbor))
        await actions.newSession(in: workspace, presenter: nil)
        #expect(actions.launcher.prompt != nil)
        #expect(await Poll.until { window.attachedSheet != nil }, "the sheet is up")
        let sheet = try #require(window.attachedSheet)
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The sheet's slide-in.
        return sheet
    }

    /// The text field that has the keyboard in `sheet`, if any (its field editor's delegate).
    func focusedField(in sheet: NSWindow) -> NSTextField? {
        (sheet.firstResponder as? NSTextView)?.delegate as? NSTextField
    }

    /// How far into a button from its trailing edge a click lands, in points.
    private static let clickInset: CGFloat = 12
    /// Half the height of a regular push button: from the row's bottom to its middle.
    private static let buttonHalfHeight: CGFloat = 10
    /// SwiftUI's default spacing between two buttons in an `HStack` on macOS.
    private static let buttonGap: CGFloat = 8

    /// A window point inside the sheet's trailing button (`0`: Create) or the one before it (`1`: Cancel). A sheet's
    /// SwiftUI buttons are neither `NSButton`s nor in its accessibility children, so they are placed from the layout:
    /// the button row is the last row, inset by the sheet's padding, its trailing edge under the field's; the width of
    /// the button after is that of an AppKit push button with its title (SwiftUI's bordered buttons use the same
    /// metrics).
    func buttonPoint(_ fromTrailing: Int, in sheet: NSWindow) throws -> NSPoint {
        let content = try #require(sheet.contentView)
        let padding = UITextSize.medium.scale.length(Layout.spacingXLarge)
        var trailing = content.bounds.maxX - padding
        if fromTrailing > 0 {
            let create = NSButton(title: WorktreeSheetText.create(), target: nil, action: nil)
            trailing -= create.fittingSize.width + Self.buttonGap
        }
        // Window coordinates (origin bottom-left; the hosting view is flipped, so its own are not used).
        return NSPoint(x: trailing - Self.clickInset, y: padding + Self.buttonHalfHeight)
    }

    /// Whether the sheet shows its progress row (a `ProgressView`, an `NSProgressIndicator` on macOS) now.
    func showsProgress(in sheet: NSWindow) -> Bool {
        FirstClickProbe.view(of: NSProgressIndicator.self, under: sheet.contentView) != nil
    }

    /// `shortcut`'s key-down through `NSApp.sendEvent` into `target`, then a settle.
    func press(_ shortcut: Shortcut, in target: NSWindow) async throws {
        let event = try RealKeyEvent.keyDown(for: shortcut)
        let routed = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: event.modifierFlags, timestamp: event.timestamp,
            windowNumber: target.windowNumber, context: nil, characters: event.characters ?? "",
            charactersIgnoringModifiers: event.charactersIgnoringModifiers ?? "", isARepeat: false,
            keyCode: event.keyCode
        ))
        NSApp.sendEvent(routed)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
    }

    /// The new window the router planned for lantern, opened as the system would (not made key).
    func openLantern() throws -> NSWindow {
        let id = try #require(fixture.windows.window(containing: Self.lantern), "the router planned lantern's window")
        let other = SnapshotRenderer.window(
            with: ZStack {
                ProjectWindowView(
                    windowID: id, windows: fixture.windows, picker: fixture.picker, workspaces: fixture.workspaces
                )
            }
            .environment(\.worktreeActions, actions),
            appearance: .aqua
        )
        other.orderFront(nil)
        return other
    }

    func close(_ others: [NSWindow] = []) async {
        for window in [window] + others {
            window.close()
        }
        #expect(await Poll.until { fixture.workspaces.isEmpty })
    }
}

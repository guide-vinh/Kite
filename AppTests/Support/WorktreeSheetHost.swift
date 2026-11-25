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
            service: { service }, closeProject: { _ in .closed }, report: { _, _ in }, forgetRecent: { _ in },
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

    /// The role SwiftUI's buttons report in the accessibility tree.
    private static let buttonRole = NSAccessibility.Role.button.rawValue
    /// The press an assistive app sends (AXPress, VoiceOver's VO-Space), as SwiftUI's elements answer it.
    private static let pressSelector = "accessibilityPerformPress"

    /// The sheet's button labelled `label` in its accessibility tree (SwiftUI's element, found as an assistive app
    /// finds it), once the tree has it; `nil` when the button is not exposed.
    func button(_ label: String, in sheet: NSWindow) async -> NSObject? {
        LayoutElementCollector.enableAccessibility()
        var found: NSObject?
        _ = await Poll.until {
            var visited: Set<ObjectIdentifier> = []
            found = sheet.contentView.flatMap { Self.find(label, in: $0, visited: &visited) }
            return found != nil
        }
        return found
    }

    /// The window point at the centre of `node`'s accessibility frame (where a click on it lands).
    func centre(of node: NSObject, in sheet: NSWindow) -> NSPoint {
        let frame = AccessibilityNodeInfo(node: node).screenFrame
        return sheet.convertPoint(fromScreen: NSPoint(x: frame.midX, y: frame.midY))
    }

    /// Sends `node` the accessibility press, as VoiceOver's VO-Space does.
    func pressAccessibly(_ node: NSObject) {
        let selector = NSSelectorFromString(Self.pressSelector)
        #expect(node.responds(to: selector), "the button answers the press")
        _ = node.perform(selector)
    }

    /// A depth-first walk of views (subviews and accessibility children) and SwiftUI elements (their children).
    private static func find(_ label: String, in object: NSObject, visited: inout Set<ObjectIdentifier>) -> NSObject? {
        guard visited.insert(ObjectIdentifier(object)).inserted else {
            return nil
        }
        let children: [Any]
        if let view = object as? NSView {
            children = (view.accessibilityChildren() ?? []) + view.subviews
        } else {
            let info = AccessibilityNodeInfo(node: object)
            if info.label == label, info.role == buttonRole, info.screenFrame.width > 0 {
                return object
            }
            children = info.children
        }
        for case let child as NSObject in children {
            if let hit = find(label, in: child, visited: &visited) {
                return hit
            }
        }
        return nil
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

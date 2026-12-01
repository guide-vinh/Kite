import AppKit
import CoreKit
@testable import Kite
import SwiftUI

/// The real project window (`ProjectWindowContent`, fakes only) with a real project switcher in its environment, whose
/// `open` opens the card as Window > Switch Project… does; the workspace's hook is installed as `ProjectWindowView`
/// does. A `sibling` (a view the test gives the keyboard first) sits in the content's bottom-left corner.
@MainActor
struct ProjectSwitcherWindow {
    typealias Fixture = ProjectSwitcherFixture

    let tool: ToolWindowsWindow
    let fixture: ProjectSwitcherFixture
    let window: NSWindow

    var workspace: WorkspaceViewModel {
        tool.workspace
    }

    var viewModel: ProjectSwitcherViewModel {
        fixture.viewModel
    }

    static func make(
        keymap: Keymap = ShortcutRegistry.keymap(for: .jetBrains),
        files: [URL] = [ToolWindowsWindow.swiftFile],
        gitStatus: GitRepositoryStatus = GitStatusFactory.status(root: SnapshotProject.root),
        sibling: NSView? = nil
    ) async throws -> ProjectSwitcherWindow {
        let root = SnapshotProject.root
        let fixture = ProjectSwitcherFixture(open: [root, Fixture.web, Fixture.term])
        let tool = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: false, sessions: [], gitStatus: gitStatus, files: files,
            wrap: { content in
                AnyView(content
                    .overlay(alignment: .bottomLeading) { sibling.map(HostedViewSlot.init(view:)) }
                    .environment(\.projectSwitcher, fixture.viewModel)
                    .environment(\.keymap, keymap))
            }
        )
        let switcher = fixture.viewModel
        tool.workspace.dismissProjectSwitcher = {
            switcher.dismiss(in: root)
        }
        tool.workspace.isProjectSwitcherPresented = {
            switcher.isPresented(in: root)
        }
        return ProjectSwitcherWindow(tool: tool, fixture: fixture, window: tool.window)
    }

    func open() {
        viewModel.present(workspace.projectSwitcherContext(presenter: fixture.presenter))
    }

    /// The card's field, once it is in the window.
    func field() -> FocusOnAppearTextField? {
        window.contentView.flatMap(Self.field(in:))
    }

    /// The field editor, when the card's field has the keyboard.
    func fieldEditor() -> NSTextView? {
        guard let editor = field()?.currentEditor() as? NSTextView, window.firstResponder === editor else {
            return nil
        }
        return editor
    }

    /// The switcher's field edits with the keyboard (another card's field may still be fading out).
    func switcherFieldHasKeyboard() -> Bool {
        // The field being edited is the field editor's delegate, typed only as the delegate protocol.
        let edited = (window.firstResponder as? NSTextView)?.delegate as AnyObject?
        guard let field = edited as? FocusOnAppearTextField,
              let coordinator = field.delegate as? QuickOpenField.Coordinator
        else {
            return false
        }
        return coordinator.viewModel as AnyObject === viewModel
    }

    func close() async {
        await tool.close()
    }

    private static func field(in view: NSView) -> FocusOnAppearTextField? {
        if let field = view as? FocusOnAppearTextField {
            return field
        }
        return view.subviews.lazy.compactMap(field(in:)).first
    }
}

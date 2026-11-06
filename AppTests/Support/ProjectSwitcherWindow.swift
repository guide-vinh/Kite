import AppKit
@testable import Kite
import SwiftUI

/// The real project window (`ProjectWindowContent`, fakes only) with a real project switcher in its environment, whose
/// `open` opens the card as Window > Switch Project… does; the workspace's hook is installed as `ProjectWindowView`
/// does.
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
        files: [URL] = [ToolWindowsWindow.swiftFile]
    ) async throws -> ProjectSwitcherWindow {
        let root = SnapshotProject.root
        let fixture = ProjectSwitcherFixture(open: [root, Fixture.web, Fixture.term])
        let tool = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: false, sessions: [], files: files,
            wrap: { content in
                AnyView(content
                    .environment(\.projectSwitcher, fixture.viewModel)
                    .environment(\.keymap, keymap))
            }
        )
        let switcher = fixture.viewModel
        tool.workspace.dismissProjectSwitcher = {
            switcher.dismiss(in: root)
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

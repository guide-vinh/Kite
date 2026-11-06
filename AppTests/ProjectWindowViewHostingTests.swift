import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The real `ProjectWindowView` in a window: it claims its workspace by itself, so its `content` goes from the loading
/// branch to the workspace, and the workspace's `hostsWindow` comes from the real `ProjectWindowObserver`, as in the
/// app. Other tests install their own matcher on `ProjectWindowContent`, which is how ⌃⌘P and double-⇧ were dead in the
/// app with every test green (brief 31, F8).
@MainActor
struct ProjectWindowViewHostingTests {
    @MainActor
    private struct Hosted {
        let project: SnapshotProject
        let fixture: ProjectSwitcherFixture
        let workspace: WorkspaceViewModel
        let window: NSWindow

        var opener: ProjectSwitcherOpener {
            let window = window
            return ProjectSwitcherOpener(
                switcher: fixture.viewModel, keyWindow: { window }, modalWindow: { nil }
            )
        }

        func toggle() -> Bool {
            opener.toggle(in: workspace, presenter: fixture.presenter)
        }

        func cardField() -> FocusOnAppearTextField? {
            window.contentView.flatMap(Self.field(in:))
        }

        /// Closes the workspace first, so the window's own close finds nothing left to do.
        func close() async {
            await project.close()
            window.close()
        }

        private static func field(in view: NSView) -> FocusOnAppearTextField? {
            if let field = view as? FocusOnAppearTextField {
                return field
            }
            return view.subviews.lazy.compactMap(field(in:)).first
        }
    }

    private func hosted() async throws -> Hosted {
        let root = SnapshotProject.root
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: root)))
        let fixture = ProjectSwitcherFixture(open: [root, ProjectSwitcherFixture.web])
        let view = ProjectWindowView(
            url: root, picker: project.picker, workspaces: project.workspaces, rail: fixture.rail,
            projectSwitcher: fixture.viewModel
        )
        // A `WindowGroup` reads its content as a view list, as a stack does; a bare hosting controller does not, and
        // the bug did not show there.
        let window = SnapshotRenderer.window(with: ZStack { view }, appearance: .aqua)
        var claimed: WorkspaceViewModel?
        #expect(await Poll.until {
            claimed = project.workspaces.existingWorkspace(for: root)
            return claimed?.hostsWindow != nil
        })
        return try Hosted(project: project, fixture: fixture, workspace: #require(claimed), window: window)
    }

    /// Asked again after the card opened, when SwiftUI's update of the window is long over: an observer that went away
    /// with the loading branch can still answer for a moment after the workspace arrives.
    @Test func theKeyOpensAndClosesTheCardThroughTheRealWindowMatcher() async throws {
        let hosted = try await hosted()
        #expect(await Poll.until { hosted.toggle() })
        #expect(hosted.fixture.viewModel.isPresented(in: SnapshotProject.root))
        #expect(await Poll.until { hosted.cardField() != nil }, "the card is in the window")
        #expect(hosted.toggle())
        #expect(!hosted.fixture.viewModel.isPresented)
        await hosted.close()
    }

    @Test func doubleShiftFindsTheWindowThroughTheRealMatcher() async throws {
        let hosted = try await hosted()
        let (workspace, window) = (hosted.workspace, hosted.window)
        let opener = SearchEverywhereOpener(
            workspaces: { [workspace] }, keyWindow: { window }, modalWindow: { nil }
        )
        #expect(await Poll.until { opener.open() })
        #expect(workspace.searchEverywhere.isPresented)
        await hosted.close()
    }
}

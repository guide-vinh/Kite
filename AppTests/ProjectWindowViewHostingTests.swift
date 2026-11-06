import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The real `ProjectWindowView` in a window: it claims its workspace by itself, so its `content` goes from the loading
/// branch to the workspace, and the workspace's hooks (`hostsWindow`, `windowActivator`, `dismissProjectSwitcher`) and
/// the switcher's activation order come from the real `ProjectWindowObserver`, as in the app. Other tests install their
/// own hooks on `ProjectWindowContent`, which is how ⌃⌘P and double-⇧ were dead in the app with every test green
/// (brief 31, F8).
@MainActor
struct ProjectWindowViewHostingTests {
    private static let web = ProjectSwitcherFixture.web
    private static let term = ProjectSwitcherFixture.term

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

        /// SwiftUI's update for the workspace is over: one observer is left in the window. Hooks bound to an outgoing
        /// observer still answer until here, so a check before it proves nothing.
        func windowUpdateIsOver() async -> Bool {
            await Poll.until { window.contentView.map(Self.observers(in:))?.count == 1 }
        }

        /// The open projects in list order, as the card of the window of `current` lists them.
        func openOrder(current: URL) -> [URL] {
            let switcher = fixture.viewModel
            switcher.present(fixture.context(current))
            defer { switcher.dismiss() }
            return switcher.sections.first?.rows.map(\.id) ?? []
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

        private static func observers(in view: NSView) -> [ProjectWindowObserverView] {
            let own = (view as? ProjectWindowObserverView).map { [$0] } ?? []
            return own + view.subviews.flatMap(observers(in:))
        }
    }

    private func hosted() async throws -> Hosted {
        let root = SnapshotProject.root
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: root)))
        let fixture = ProjectSwitcherFixture(open: [Self.web, Self.term, root]) // Root last: its activation shows.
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
        #expect(await hosted.windowUpdateIsOver())
        let (workspace, window) = (hosted.workspace, hosted.window)
        let opener = SearchEverywhereOpener(
            workspaces: { [workspace] }, keyWindow: { window }, modalWindow: { nil }
        )
        #expect(await Poll.until { opener.open() })
        #expect(workspace.searchEverywhere.isPresented)
        await hosted.close()
    }

    /// `WorkspaceViewModel.bringWindowForward()` is what the quit questions call; `QuitQuestionOrderTests` installs its
    /// own activator, so only here it reaches the window through the real observer. Nothing awaits between ordering and
    /// reading the order, so no other test's window gets in between.
    @Test func theQuitQuestionPathBringsTheRealWindowForward() async throws {
        let hosted = try await hosted()
        #expect(await hosted.windowUpdateIsOver())
        let (workspace, window) = (hosted.workspace, hosted.window)
        let other = NSWindow(contentRect: window.frame, styleMask: .titled, backing: .buffered, defer: false)
        other.isReleasedWhenClosed = false
        defer { other.close() }
        window.orderFront(nil)
        other.orderFront(nil)
        #expect(other.orderedIndex < window.orderedIndex, "the window starts behind the other one")
        workspace.bringWindowForward()
        #expect(window.orderedIndex < other.orderedIndex, "the window comes in front")
        window.orderOut(nil)
        #expect(!window.isVisible)
        workspace.bringWindowForward()
        #expect(window.isVisible, "a window ordered out comes back")
        await hosted.close()
    }

    /// `KeyAppearanceWindow` always reads as key, so the project is reported once when it becomes known; the window
    /// becoming key again is the notification AppKit posts.
    @Test func theWindowBecomingKeyReachesTheSwitchersActivationOrder() async throws {
        let hosted = try await hosted()
        #expect(await hosted.windowUpdateIsOver())
        let root = SnapshotProject.root
        #expect(hosted.openOrder(current: Self.web) == [root, Self.term, Self.web], "reported at once")
        hosted.fixture.viewModel.projectActivated(Self.term)
        #expect(hosted.openOrder(current: Self.web) == [Self.term, root, Self.web])
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: hosted.window)
        #expect(hosted.openOrder(current: Self.web) == [root, Self.term, Self.web], "the real window became key")
        await hosted.close()
    }

    /// Search Everywhere replaces the card through the workspace's `dismissProjectSwitcher`, which the real view
    /// installs. A card shown for another project stays: the hook closes this window's only.
    @Test func anotherCardClosesTheSwitcherThroughTheRealInstall() async throws {
        let hosted = try await hosted()
        #expect(await hosted.windowUpdateIsOver())
        #expect(await Poll.until { hosted.toggle() })
        #expect(await Poll.until { hosted.cardField() != nil }, "the card is in the window")
        let card = hosted.cardField()
        hosted.workspace.showSearchEverywhere(.all)
        #expect(!hosted.fixture.viewModel.isPresented)
        #expect(await Poll.until { hosted.cardField() !== card }, "the card left the window")
        hosted.workspace.searchEverywhere.dismiss()
        hosted.fixture.viewModel.present(hosted.fixture.context(Self.web))
        hosted.workspace.showSearchEverywhere(.all)
        #expect(hosted.fixture.viewModel.isPresented(in: Self.web))
        hosted.fixture.viewModel.dismiss()
        await hosted.close()
    }
}

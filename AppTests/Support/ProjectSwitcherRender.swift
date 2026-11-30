import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI

/// The real project window with the rail's sample projects (`ProjectRailFixture`: mixed status, 6 open) and the real
/// project switcher over the rail and five recents, one missing, at a text size and theme: what the switcher snapshots
/// and the minimum-window checks draw.
@MainActor
struct ProjectSwitcherRender {
    static let recents = ["kite-docs", "swift-collections", "harbor-lights", "old-api", "Dự án mẫu 🚀"].map {
        URL(filePath: "/Developer/Archive/\($0)", directoryHint: .isDirectory)
    }

    static let missing = recents[3]

    /// A 40-character project name.
    static let longName = "woodland-harvest-notebook-ink-compass-v2"

    /// A project under the home directory whose `~`-path does not fit a row, so the row truncates it in the middle.
    static var longProject: URL {
        FileManager.default.homeDirectoryForCurrentUser.appending(
            path: "Documents/GitHub/calm-pond/platform-services/backend/apps/\(longName)", directoryHint: .isDirectory
        )
    }

    let project: SnapshotProject
    let railFixture: ProjectRailFixture
    let opener: FakeProjectOpener
    let switcher: ProjectSwitcherViewModel
    let workspace: WorkspaceViewModel
    let window: NSWindow

    static func window(
        size: NSSize = SnapshotRenderer.windowSize,
        textSize: UITextSize,
        appearance: NSAppearance.Name,
        theme: ThemeID,
        projectCount: Int = 6,
        hasRecents: Bool = true,
        current: URL = SnapshotProject.root,
        locale: String = "en",
        icons: ProjectIconStore? = nil
    ) async throws -> ProjectSwitcherRender {
        // The window's header names the rail's branch of the shown project (another `current` is a rail sample on
        // "main").
        let status = current == SnapshotProject.root
            ? ProjectRailFixture.currentStatus : GitStatusFactory.status(root: SnapshotProject.root)
        let project = SnapshotProject(gitResult: .success(status))
        let workspace = try await open(current, in: project)
        let railFixture = ProjectRailFixture(current: current, projectCount: projectCount, state: .repository(status))
        let opener = railFixture.opener
        opener.recentItems = hasRecents
            ? recents.map { RecentProjectItem(url: $0, isAvailable: $0 != missing) }
            : []
        let switcher = ProjectSwitcherViewModel(
            source: ProjectSwitcherRailSource(rail: railFixture.rail, opener: opener), rail: railFixture.rail
        )
        await railFixture.pollOnce()
        // As `ProjectWindowHooks` installs it: the editor's empty state makes way under the card (POL1).
        workspace.isProjectSwitcherPresented = { [url = workspace.project.url] in switcher.isPresented(in: url) }
        let palette = Palette(theme: theme)
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.palette, palette)
            .environment(\.uiScale, textSize.scale)
            .environment(\.projectRail, railFixture.rail)
            .environment(\.projectSwitcher, switcher)
            .environment(\.keymap, ShortcutRegistry.keymap(for: .jetBrains))
            .environment(\.locale, Locale(identifier: locale))
            .environment(\.projectIcons, icons)
            .tint(palette.accent)
        let window = SnapshotRenderer.window(with: content, appearance: appearance, size: size)
        return ProjectSwitcherRender(
            project: project, railFixture: railFixture, opener: opener, switcher: switcher, workspace: workspace,
            window: window
        )
    }

    /// The sample project, then `current`'s own workspace when it is another folder (its tree shows the same names).
    private static func open(_ current: URL, in project: SnapshotProject) async throws -> WorkspaceViewModel {
        guard let sample = await project.open() else {
            throw ProjectOpenError.notFound(path: SnapshotProject.root.path(percentEncoded: false))
        }
        guard current != SnapshotProject.root else {
            return sample
        }
        await project.fixture.lister.setChildren([FileNodeFactory.file("README.md", in: current)], of: current)
        return project.workspaces.workspace(for: Project(url: current))
    }

    func present() {
        switcher.present(ProjectSwitcherContext(
            projectURL: workspace.project.url, errors: nil, presenter: FakeProjectPresenter()
        ))
    }

    /// The card's field, once it is in the window.
    func field() async -> NSView? {
        var found: NSView?
        _ = await Poll.until {
            found = window.contentView.flatMap(Self.field(in:))
            return found != nil
        }
        return found
    }

    func close() async {
        railFixture.stop()
        project.workspaces.close(workspace.project.url)
        await project.close()
        window.close()
    }

    private static func field(in view: NSView) -> NSView? {
        if view is FocusOnAppearTextField {
            return view
        }
        return view.subviews.lazy.compactMap(field(in:)).first
    }
}

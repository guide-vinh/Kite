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
        hasRecents: Bool = true
    ) async throws -> ProjectSwitcherRender {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        guard let workspace = await project.open() else {
            throw ProjectOpenError.notFound(path: SnapshotProject.root.path(percentEncoded: false))
        }
        let railFixture = ProjectRailFixture(projectCount: projectCount)
        let opener = railFixture.opener
        opener.recentItems = hasRecents
            ? recents.map { RecentProjectItem(url: $0, isAvailable: $0 != missing) }
            : []
        let switcher = ProjectSwitcherViewModel(
            source: ProjectSwitcherRailSource(rail: railFixture.rail, opener: opener), rail: railFixture.rail
        )
        await railFixture.pollOnce()
        let palette = Palette(theme: theme)
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.palette, palette)
            .environment(\.uiScale, textSize.scale)
            .environment(\.projectRail, railFixture.rail)
            .environment(\.projectSwitcher, switcher)
            .environment(\.keymap, ShortcutRegistry.keymap(for: .jetBrains))
            .environment(\.locale, Locale(identifier: "en"))
            .tint(palette.accent)
        let window = SnapshotRenderer.window(with: content, appearance: appearance, size: size)
        return ProjectSwitcherRender(
            project: project, railFixture: railFixture, opener: opener, switcher: switcher, workspace: workspace,
            window: window
        )
    }

    func present() {
        switcher.present(ProjectSwitcherContext(
            projectURL: SnapshotProject.root, errors: nil, presenter: FakeProjectPresenter()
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

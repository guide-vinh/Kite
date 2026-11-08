import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The real `ProjectWindowView` with no file open, so the editor panel shows "No file open"
/// (`EditorEmptyStateView`), at a chosen UI text size, for the fit checks of brief 31 F12.
@MainActor
struct EmptyStateWindow {
    /// The tab strip's line under the band, left out of what `inkGaps` reads as the panel's content.
    private static let stripLine: CGFloat = 1

    let project: SnapshotProject
    let window: NSWindow
    let workspace: WorkspaceViewModel
    let textSize: UITextSize
    let rail: ProjectRailViewModel

    static func make(
        textSize: UITextSize,
        appearance: NSAppearance.Name,
        gitStatus: GitRepositoryStatus? = nil,
        size: (ProjectRailViewModel) -> NSSize
    ) async throws -> EmptyStateWindow {
        let root = SnapshotProject.root
        let project = SnapshotProject(gitResult: .success(gitStatus ?? GitStatusFactory.status(root: root)))
        project.fixture.store.set(textSize, for: AppSettings.uiTextSize)
        let workspace = try #require(await project.open()) // The view then claims this workspace.
        let fixture = ProjectSwitcherFixture(open: [root, ProjectSwitcherFixture.web])
        let theme = AppearanceSettingsViewModel(
            store: project.fixture.store, appearanceApplier: FakeAppearanceApplier()
        )
        let view = ProjectWindowView(
            url: root, picker: project.picker, workspaces: project.workspaces,
            rail: fixture.rail, projectSwitcher: fixture.viewModel
        ).appTheme(theme)
        let window = SnapshotRenderer.window(with: view, appearance: appearance, size: size(fixture.rail))
        #expect(await Poll.until { workspace.hostsWindow != nil && workspace.tree.isRootLoaded })
        return EmptyStateWindow(
            project: project, window: window, workspace: workspace, textSize: textSize, rail: fixture.rail
        )
    }

    func close() async {
        await project.close()
        window.close()
    }

    /// The window's smallest content size at this text size (`ProjectWindowContent`'s minimum frame).
    static func minimumSize(_ textSize: UITextSize, rail: ProjectRailViewModel) -> NSSize {
        NSSize(
            width: rail.windowMinWidth(at: textSize.scale),
            height: textSize.scale.length(Layout.windowMinHeight)
        )
    }

    /// Resizes the window as a user's drag does, then lets the layout settle.
    func resize(to size: NSSize) async throws {
        window.setContentSize(size)
        try await settle()
    }

    /// Lets SwiftUI apply state changes, then lays the window out.
    func settle() async throws {
        window.layoutIfNeeded()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
    }

    /// The main column's SwiftUI host: the editor panel, tab band included.
    var paneHost: NSView? {
        guard let content = window.contentView else {
            return nil
        }
        let splits = Self.views(in: content).compactMap { $0 as? NSSplitView }
        let rows = splits.first { !$0.isVertical }
        return rows?.arrangedSubviews.first.flatMap { Self.views(in: $0).first { $0 is NSHostingView<AnyView> } }
    }

    /// The panel's frame in window coordinates.
    var paneFrame: NSRect {
        paneHost.map { $0.convert($0.bounds, to: nil) } ?? .zero
    }

    /// Blank points between the panel body's edges and what is drawn in it. The stack is top-aligned once it overflows
    /// (`WorkspaceView`), so overflow shows as no gap above it, however much of its lower part is cut. The strip's line
    /// and the panel's rounded corners are left out. `nil` when nothing is drawn.
    func inkGaps() -> NSEdgeInsets? {
        window.layoutIfNeeded()
        window.displayIfNeeded()
        guard let paneHost, let bitmap = paneHost.bitmapImageRepForCachingDisplay(in: paneHost.bounds) else {
            return nil
        }
        paneHost.cacheDisplay(in: paneHost.bounds, to: bitmap)
        let scale = CGFloat(bitmap.pixelsWide) / max(paneHost.bounds.width, 1)
        let band = textSize.scale.length(Layout.editorTabBandHeight) + Self.stripLine
        let corner = Int(Layout.Radius.panel * scale)
        let rows = Int(band * scale) ..< bitmap.pixelsHigh
        let columns = corner ..< bitmap.pixelsWide - corner
        let blank = bitmap.colorAt(x: columns.lowerBound, y: rows.lowerBound + rows.count / 2)
        let inked = rows.flatMap { y in
            columns.compactMap { x in Self.differs(bitmap.colorAt(x: x, y: y), blank) ? (x, y) : nil }
        }
        guard let top = inked.map(\.1).min(), let bottom = inked.map(\.1).max(),
              let left = inked.map(\.0).min(), let right = inked.map(\.0).max()
        else {
            return nil
        }
        return NSEdgeInsets(
            top: CGFloat(top - rows.lowerBound) / scale,
            left: CGFloat(left - columns.lowerBound) / scale,
            bottom: CGFloat(rows.upperBound - 1 - bottom) / scale,
            right: CGFloat(columns.upperBound - 1 - right) / scale
        )
    }

    private static func differs(_ first: NSColor?, _ second: NSColor?) -> Bool {
        guard let first = first?.usingColorSpace(.sRGB), let second = second?.usingColorSpace(.sRGB) else {
            return false
        }
        return abs(first.redComponent - second.redComponent) > PixelProbe.tolerance
            || abs(first.greenComponent - second.greenComponent) > PixelProbe.tolerance
            || abs(first.blueComponent - second.blueComponent) > PixelProbe.tolerance
    }

    private static func views(in view: NSView) -> [NSView] {
        [view] + view.subviews.flatMap(views(in:))
    }
}

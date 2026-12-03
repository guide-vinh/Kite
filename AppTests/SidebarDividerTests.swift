import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Floating Glass piece E1 (Kite's own split view, replacing `NavigationSplitView`): the sidebar has no surface of its
/// own and no divider is drawn, so ONE shell (`ShellGlassBackground`) shows through the sidebar with no seam: no line
/// at the rail | sidebar edge (x 52) or at the sidebar's trailing edge (x 312), checked on the FLAT shell
/// (Transparency off; pixels on the glass are not reliable), and one material view in glass mode. The divider's hit
/// area is covered by `WorkspaceColumnsCoordinatorTests` and `FloatingShellEdgesTests`.
@MainActor
struct SidebarDividerTests {
    /// How far into the sidebar and into the gutter the reference pixels sit.
    private static let probeOffset: CGFloat = 3
    /// How far above the window's bottom edge the pixels are read: below the glow and below the tree's rows, above the
    /// rail's footer buttons.
    private static let probeFromBottom: CGFloat = 60
    /// Half a Retina pixel, to land on the pixel just before an edge.
    private static let halfPixel: CGFloat = 0.25

    private func openWindow(
        theme: ThemeID, appearance: NSAppearance.Name, transparency: Bool = false
    ) async throws -> (SnapshotProject, ProjectRailFixture, NSWindow) {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        project.fixture.store.set(theme, for: AppSettings.appTheme)
        project.fixture.store.set(transparency, for: AppSettings.usesTransparency)
        let workspace = try #require(await project.open())
        let rail = ProjectRailFixture()
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.projectRail, rail.rail)
            .environment(\.palette, Palette(theme: theme))
        let window = SnapshotRenderer.window(with: content, appearance: appearance)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        return (project, rail, window)
    }

    private func close(_ project: SnapshotProject, _ rail: ProjectRailFixture, _ window: NSWindow) async {
        rail.stop()
        await project.close()
        window.close()
    }

    private func views<T: NSView>(of _: T.Type, in window: NSWindow) throws -> [T] {
        var found: [T] = []
        var stack = try [#require(window.contentView)]
        while let view = stack.popLast() {
            if let match = view as? T {
                found.append(match)
            }
            stack.append(contentsOf: view.subviews)
        }
        return found
    }

    @Test func theSplitDrawsNoDividerAndTheGlassIsOneMaterial() async throws {
        let (project, rail, window) = try await openWindow(theme: .kiteSky, appearance: .aqua, transparency: true)
        let split = try #require(views(of: WorkspaceColumnSplitView.self, in: window).first)
        #expect(split.dividerThickness == 0)
        #expect(split.subviews.count == split.arrangedSubviews.count, "no divider subview")
        let materials = try views(of: NSVisualEffectView.self, in: window)
        #expect(materials.count == 1, "\(materials.count) material views")
        #expect(materials.first?.material == Palette.shellMaterial)
        await close(project, rail, window)
    }

    /// No line at `edge` (window x): the pixel before it and the one at it match the shell `probeOffset` before it,
    /// and the shell `probeOffset` after it matches too.
    private func expectNoLine(at edge: CGFloat, in window: NSWindow, _ label: String) async throws {
        let y = window.frame.height - Self.probeFromBottom // From the content view's top-left corner.
        let shell = try #require(PixelProbe.color(in: window, at: CGPoint(x: edge - Self.probeOffset, y: y)))
        let points = [
            CGPoint(x: edge - Self.halfPixel, y: y), CGPoint(x: edge, y: y),
            CGPoint(x: edge + Self.probeOffset, y: y),
        ]
        let clear = await Poll.until {
            points.allSatisfy { PixelProbe.matches(PixelProbe.color(in: window, at: $0), shell) }
        }
        let line = points.map { String(describing: PixelProbe.color(in: window, at: $0)) }
        #expect(clear, "\(label): \(line) at x \(edge) vs shell \(shell)")
    }

    @Test(
        .tags(.rendering),
        .runsRendering,
        arguments: [ThemeID.kiteSky, .highContrast],
        [NSAppearance.Name.aqua, .darkAqua]
    )
    func noSeamAtTheRailOrTheSidebarsTrailingEdgeOnTheFlatShell(
        theme: ThemeID, appearance: NSAppearance.Name
    ) async throws {
        let (project, rail, window) = try await openWindow(theme: theme, appearance: appearance)
        let split = try #require(views(of: WorkspaceColumnSplitView.self, in: window).first)
        let sidebar = try #require(split.arrangedSubviews.first)
        let leading = split.convert(NSPoint(x: sidebar.frame.minX, y: 0), to: nil).x
        let trailing = split.convert(NSPoint(x: sidebar.frame.maxX, y: 0), to: nil).x
        #expect(abs(leading - CGFloat(rail.rail.columnWidth(at: .medium))) <= Self.halfPixel)
        try await expectNoLine(at: leading, in: window, "\(theme) \(appearance.rawValue) rail edge")
        try await expectNoLine(at: trailing, in: window, "\(theme) \(appearance.rawValue) sidebar edge")
        await close(project, rail, window)
    }
}

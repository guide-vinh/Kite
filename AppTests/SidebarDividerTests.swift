import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Lead must-fix M1 (Floating Glass piece B): `NavigationSplitView`'s system-grey divider at the sidebar's trailing
/// edge is invisible (`SplitDividerHidingView`), checked on the FLAT shell (Transparency off; pixels on the glass are
/// not reliable). The divider's resize hit area is covered by
/// `FloatingShellEdgesTests.columnDividerStillResizesTheSidebar`.
@MainActor
struct SidebarDividerTests {
    /// How far into the sidebar and into the gutter the reference pixels sit.
    private static let probeOffset: CGFloat = 3
    /// How far above the window's bottom edge the pixels are read: below the glow and below the tree's rows.
    private static let probeFromBottom: CGFloat = 24
    /// Half a Retina pixel, to land inside the 0.5 pt divider.
    private static let halfPixel: CGFloat = 0.25

    private func openWindow(theme: ThemeID, appearance: NSAppearance.Name) async throws
        -> (SnapshotProject, NSWindow)
    {
        let project = SnapshotProject(gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)))
        project.fixture.store.set(theme, for: AppSettings.appTheme)
        project.fixture.store.set(false, for: AppSettings.usesTransparency) // The flat shell.
        let workspace = try #require(await project.open())
        let palette = Palette(theme: theme)
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: workspace).environment(\.palette, palette), appearance: appearance
        )
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        return (project, window)
    }

    private func columnSplit(in window: NSWindow) throws -> NSSplitView {
        var found: NSSplitView?
        var stack = try [#require(window.contentView)]
        while let view = stack.popLast(), found == nil {
            if let split = view as? NSSplitView, split.isVertical {
                found = split
            }
            stack.append(contentsOf: view.subviews)
        }
        return try #require(found)
    }

    @Test func theSplitViewsDividerSubviewIsTransparent() async throws {
        let (project, window) = try await openWindow(theme: .kiteSky, appearance: .aqua)
        let split = try columnSplit(in: window)
        let dividers = SplitDividerHidingView.dividerViews(of: split)
        #expect(!dividers.isEmpty, "no divider subview found")
        #expect(await Poll.until { dividers.allSatisfy { $0.alphaValue == 0 } })
        // Panes stay visible; the sidebar pane clips (it drew a hairline past its trailing edge).
        #expect(split.arrangedSubviews.allSatisfy { $0.alphaValue == 1 })
        #expect(split.arrangedSubviews.first?.clipsToBounds == true)
        await project.close()
        window.close()
    }

    @Test(arguments: [ThemeID.kiteSky, .highContrast], [NSAppearance.Name.aqua, .darkAqua])
    func noLineAtTheSidebarsTrailingEdgeOnTheFlatShell(theme: ThemeID, appearance: NSAppearance.Name) async throws {
        let (project, window) = try await openWindow(theme: theme, appearance: appearance)
        let split = try columnSplit(in: window)
        let sidebar = try #require(split.arrangedSubviews.first)
        let edge = split.convert(NSPoint(x: sidebar.frame.maxX, y: 0), to: nil).x
        let y = window.frame.height - Self.probeFromBottom // From the content view's top-left corner.
        let shell = try #require(PixelProbe.color(in: window, at: CGPoint(x: edge - Self.probeOffset, y: y)))
        // The divider is 0.5 pt (one Retina pixel) just before the edge: read that pixel and the one after it.
        let points = [CGPoint(x: edge - Self.halfPixel, y: y), CGPoint(x: edge, y: y)]
        let clear = await Poll.until {
            points.allSatisfy { PixelProbe.matches(PixelProbe.color(in: window, at: $0), shell) }
        }
        let line = points.map { String(describing: PixelProbe.color(in: window, at: $0)) }
        #expect(clear, "\(theme) \(appearance.rawValue): \(line) at x \(edge) vs shell \(shell)")
        let gutter = PixelProbe.color(in: window, at: CGPoint(x: edge + Self.probeOffset, y: y))
        #expect(PixelProbe.matches(gutter, shell), "\(theme): gutter \(String(describing: gutter)) vs \(shell)")
        await project.close()
        window.close()
    }
}

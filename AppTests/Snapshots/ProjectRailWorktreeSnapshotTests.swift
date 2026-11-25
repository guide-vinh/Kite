import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), G5-C phase 1: the rail with harbor, atlas and harbor's two linked
/// worktrees (`ProjectRailWorktreeFixture`, ai-session-1 current) in both design variants, collapsed and expanded, in
/// Kite Sky Medium light and Extra Large dark. Files: `rail-worktrees-<A|B>-<collapsed|expanded>-<size>-<appearance>`.
@MainActor
struct ProjectRailWorktreeSnapshotTests {
    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let variants: [(String, ProjectRailWorktreeStyle)] = [("A", .ownTiles), ("B", .grouped)]
    /// Tall enough for the coordinator tile, the header, four tiles and the footer at Medium (scaled per size).
    private static let railHeight: CGFloat = 400

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func variants() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for (letter, style) in Self.variants {
            for expanded in [false, true] {
                let fixture = ProjectRailWorktreeFixture(expanded: expanded)
                await fixture.load()
                for size in matrix.sizes(Self.sizes) {
                    for (name, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                        let file = "rail-worktrees-\(letter)-\(expanded ? "expanded" : "collapsed")-\(size.rawValue)"
                        try await render(
                            fixture, style: style, size: size, appearance: appearance, as: file, name: name,
                            in: directory
                        )
                    }
                }
                fixture.stop()
            }
        }
    }

    private func render(
        _ fixture: ProjectRailWorktreeFixture, style: ProjectRailWorktreeStyle, size: UITextSize,
        appearance: NSAppearance.Name, as file: String, name: String, in directory: URL
    ) async throws {
        let palette = Palette(theme: .kiteSky)
        let rail = ProjectRailView(viewModel: fixture.rail, current: ProjectRailWorktreeFixture.session, errors: nil)
            .frame(width: fixture.rail.railWidth(at: size.scale))
            .background(palette.shellBackground)
            .environment(\.worktreeActions, fixture.actions)
            .environment(\.projectRailWorktreeStyle, style)
            .environment(\.palette, palette)
            .environment(\.uiScale, size.scale)
            .tint(palette.accent)
        let windowSize = NSSize(width: fixture.rail.railWidth(at: size.scale), height: size.scale.length(
            ScalableLength(Self.railHeight)
        ))
        let window = SnapshotRenderer.window(with: rail, appearance: appearance, size: windowSize)
        try await SnapshotRenderer.render(window, name: file, appearance: name, in: directory)
        window.close()
    }
}

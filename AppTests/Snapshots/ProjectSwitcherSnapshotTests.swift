import AppKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), files `switcher-<state>-<size>-<theme>-<light|dark>.png`: the project
/// quick switcher in the real project window, English, fakes only. States: mixed list; filtered with highlights; no
/// matches; missing folder selected and not selected; one project with no recents. `switcher-min-*`: the minimum
/// window. `switcher-long-*`: a 40-character current project with every glyph and a `~`-path cut in the middle.
/// `switcher-vi-footer-*`: a recent row selected in Vietnamese, the footer's widest set.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ProjectSwitcherSnapshotTests {
    private typealias State = (
        name: String,
        projects: Int,
        hasRecents: Bool,
        prepare: @MainActor (ProjectSwitcherViewModel) -> Void
    )

    nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]

    private static let states: [State] = [
        ("mixed", 6, true, { _ in }),
        ("filtered", 6, true, { $0.query = "kit" }),
        ("nomatches", 6, true, { $0.query = "zzzz" }),
        ("missing-selected", 3, true, { viewModel in
            viewModel.select(viewModel.rows.first { $0.kind == .missing }, at: 0)
        }),
        ("missing-unselected", 3, true, { viewModel in
            viewModel.select(viewModel.rows.first { $0.kind == .recent }, at: 0)
        }),
        ("single", 1, false, { _ in }),
    ]

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: ProjectSwitcherSnapshotTests.self).themes([.kiteSky, .highContrast, .dusk])
    )
    func everyState(theme: ThemeID) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for state in Self.states {
            for size in matrix.sizes(Self.sizes) {
                for (appearanceName, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                    let rendered = try await ProjectSwitcherRender.window(
                        textSize: size, appearance: appearance, theme: theme, projectCount: state.projects,
                        hasRecents: state.hasRecents
                    )
                    rendered.present()
                    state.prepare(rendered.switcher)
                    let name = "switcher-\(state.name)-\(size.rawValue)-\(theme.rawValue)"
                    try await SnapshotRenderer.render(
                        rendered.window, name: name, appearance: appearanceName, in: directory
                    )
                    await rendered.close()
                }
            }
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: ProjectSwitcherSnapshotTests.self).themes([.kiteSky, .highContrast])
    )
    func longNameAndPath(theme: ThemeID) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        #expect(ProjectSwitcherRender.longName.count == 40)
        let matrix = RenderMatrix(suite: Self.self)
        for size in matrix.sizes(Self.sizes) {
            for (appearanceName, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                let rendered = try await ProjectSwitcherRender.window(
                    textSize: size, appearance: appearance, theme: theme, projectCount: 3,
                    current: ProjectSwitcherRender.longProject
                )
                rendered.present()
                rendered.switcher.select(rendered.switcher.rows.first { $0.kind == .recent }, at: 0)
                let name = "switcher-long-\(size.rawValue)-\(theme.rawValue)"
                try await SnapshotRenderer.render(
                    rendered.window, name: name, appearance: appearanceName, in: directory
                )
                await rendered.close()
            }
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: ProjectSwitcherSnapshotTests.self).themes([.kiteSky, .highContrast])
    )
    func vietnameseFooter(theme: ThemeID) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let rendered = try await ProjectSwitcherRender.window(
                textSize: .extraLarge, appearance: appearance, theme: theme, projectCount: 3, locale: "vi"
            )
            rendered.present()
            rendered.switcher.select(rendered.switcher.rows.first { $0.kind == .recent }, at: 0)
            try await SnapshotRenderer.render(
                rendered.window, name: "switcher-vi-footer-extraLarge-\(theme.rawValue)", appearance: appearanceName,
                in: directory
            )
            await rendered.close()
        }
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: ProjectSwitcherSnapshotTests.self).sizes(ProjectSwitcherSnapshotTests.sizes)
    )
    func minimumWindow(size: UITextSize) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let scale = size.scale
        let windowSize = NSSize(
            width: scale.length(Layout.windowMinWidth), height: scale.length(Layout.windowMinHeight)
        )
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).with(size: size, in: Self.sizes)
            .appearances()
        {
            let rendered = try await ProjectSwitcherRender.window(
                size: windowSize, textSize: size, appearance: appearance, theme: .kiteSky
            )
            rendered.present()
            try await SnapshotRenderer.render(
                rendered.window, name: "switcher-min-\(size.rawValue)", appearance: appearanceName, in: directory
            )
            await rendered.close()
        }
    }
}

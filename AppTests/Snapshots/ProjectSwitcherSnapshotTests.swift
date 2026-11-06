import AppKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), files `switcher-<state>-<size>-<theme>-<light|dark>.png`: the project
/// quick switcher in the real project window, English, fakes only. States: mixed list; filtered with highlights; no
/// matches; missing folder selected and not selected; one project with no recents. `switcher-min-*`: the minimum
/// window.
@MainActor
struct ProjectSwitcherSnapshotTests {
    private typealias State = (
        name: String,
        projects: Int,
        hasRecents: Bool,
        prepare: @MainActor (ProjectSwitcherViewModel) -> Void
    )

    private static let sizes: [UITextSize] = [.medium, .extraLarge]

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

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: [ThemeID.kiteSky, .highContrast, .dusk])
    func everyState(theme: ThemeID) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for state in Self.states {
            for size in Self.sizes {
                for (appearanceName, appearance) in SnapshotRenderer.appearances {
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

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: [UITextSize.medium, .extraLarge])
    func minimumWindow(size: UITextSize) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let scale = size.scale
        let windowSize = NSSize(
            width: scale.length(Layout.windowMinWidth), height: scale.length(Layout.windowMinHeight)
        )
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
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

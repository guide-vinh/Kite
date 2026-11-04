import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `rail-*`) for brief 28: the project window with the rail and six
/// sample projects in mixed states (active + dirty + Claude, dirty + terminal, clean, terminal, no repository, dirty),
/// light and dark; the same at the minimum window and in High Contrast; and the hover popover of the active and of
/// another project.
@MainActor
struct ProjectRailSnapshotTests {
    private func renderWindow(_ name: String, size: NSSize, theme: ThemeID = .kiteSky) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let palette = Palette(theme: theme)
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let project = SnapshotProject(
                gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)),
                sessions: SnapshotSessions.threeTabs()
            )
            project.fixture.store.set(theme, for: AppSettings.appTheme) // Read when the workspace is built.
            let workspace = try #require(await project.open())
            let fixture = ProjectRailFixture()
            await fixture.pollOnce()
            let content = ProjectWindowContent(viewModel: workspace)
                .environment(\.projectRail, fixture.rail)
                .environment(\.palette, palette)
                .tint(palette.accent)
            let window = SnapshotRenderer.window(with: content, appearance: appearance, size: size)
            await project.expandPackages(in: workspace)
            await SnapshotSessions.openTabs(2, in: workspace.terminal)
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            fixture.stop()
            await project.close()
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func windowWithRail() async throws {
        try await renderWindow("rail-window", size: SnapshotRenderer.windowSize)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func minimumWindowWithRail() async throws {
        try await renderWindow(
            "rail-window-min",
            size: NSSize(width: Layout.windowMinWidth, height: Layout.windowMinHeight)
        )
    }

    /// High Contrast: the darker avatar fills (white initials 7:1, brief 28 fix round 2).
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func highContrastWindowWithRail() async throws {
        try await renderWindow("rail-window-hc", size: SnapshotRenderer.windowSize, theme: .highContrast)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func popovers() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let fixture = ProjectRailFixture()
        await fixture.pollOnce()
        let items = fixture.rail.items
        let size = NSSize(width: Layout.projectRailPopoverWidth, height: Self.popoverHeight)
        for (name, index) in [("rail-popover-active", 0), ("rail-popover-other", 1)] {
            for (appearanceName, appearance) in SnapshotRenderer.appearances {
                let content = ProjectRailPopoverView(
                    item: items[index], isCurrent: index == 0,
                    shortcutSlot: fixture.rail.shortcutIndex(of: items[index].url)
                )
                .background(.background)
                let window = SnapshotRenderer.window(with: content, appearance: appearance, size: size)
                try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
                window.close()
            }
        }
        fixture.stop()
    }

    /// The rail alone in a window too short for its six tiles: they scroll, the footer stays pinned.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func overflowingRail() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let fixture = ProjectRailFixture()
        await fixture.pollOnce()
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let rail = ProjectRailView(viewModel: fixture.rail, current: SnapshotProject.root, errors: nil)
                .frame(width: Layout.projectRailWidth)
                .background(Palette(theme: .kiteSky).railBackground)
            let window = SnapshotRenderer.window(
                with: rail, appearance: appearance, size: NSSize(width: Self.overflowWidth, height: Self.overflowHeight)
            )
            try await SnapshotRenderer.render(window, name: "rail-overflow", appearance: appearanceName, in: directory)
            window.close()
        }
        fixture.stop()
    }

    /// Tile and footer states side by side on the rail (brief 28 fix round 3): default, hovered, current, current and
    /// hovered, pressed, focused; then the footer's "+" default, hovered and pressed.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func tileStates() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let fixture = ProjectRailFixture()
        await fixture.pollOnce()
        let items = fixture.rail.items
        let palette = Palette(theme: .kiteSky)
        let states: [(item: Int, current: Bool, hovered: Bool, pressed: Bool, focused: Bool)] = [
            (1, false, false, false, false), (1, false, true, false, false), (0, true, false, false, false),
            (0, true, true, false, false), (1, false, false, true, false), (1, false, false, false, true),
        ]
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let content = HStack(spacing: Self.stateSpacing) {
                ForEach(states.indices, id: \.self) { index in
                    let state = states[index]
                    ProjectRailTileContent(
                        item: items[state.item], isCurrent: state.current, isHovered: state.hovered,
                        isPressed: state.pressed, isFocused: state.focused
                    )
                }
                ForEach(Self.footerStates.indices, id: \.self) { index in
                    let (hovered, pressed) = Self.footerStates[index]
                    ProjectRailFooterButtonContent(isHovered: hovered, isPressed: pressed) {
                        Image(systemName: SymbolName.railOpenFolder)
                    }
                }
            }
            .padding(Self.stateSpacing)
            .background(palette.railBackground)
            .environment(\.palette, palette)
            let window = SnapshotRenderer.window(
                with: content, appearance: appearance, size: NSSize(width: Self.statesWidth, height: Self.statesHeight)
            )
            try await SnapshotRenderer.render(window, name: "rail-states", appearance: appearanceName, in: directory)
            window.close()
        }
        fixture.stop()
    }

    /// The footer button's (hovered, pressed) states.
    private static let footerStates = [(false, false), (true, false), (false, true)]
    private static let stateSpacing: CGFloat = 8
    private static let statesWidth: CGFloat = 640
    private static let statesHeight: CGFloat = 80

    /// A short window for the overflow evidence (fewer than six tiles fit above the footer).
    private static let overflowHeight: CGFloat = 260
    private static let overflowWidth: CGFloat = 160

    /// Room for the popover's header, branch, three status lines and the footer.
    private static let popoverHeight: CGFloat = 230
}

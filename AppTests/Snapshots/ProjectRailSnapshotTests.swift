import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `rail-*`) for brief 28: the project window with the rail and six
/// sample projects in mixed states (active + dirty + Claude, dirty + terminal, clean, terminal, no repository, dirty),
/// light and dark; the same at the minimum window and in High Contrast; and the hover popover of the active and of
/// another project. Brief 28b adds the expanded rail (`rail-expanded-*`, also High Contrast and the minimum window), a
/// colour override (`rail-color-override-*`) and the drag insertion line (`rail-dragging-*`).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ProjectRailSnapshotTests {
    private func renderWindow(
        _ name: String,
        size: NSSize,
        theme: ThemeID = .kiteSky,
        settings: @escaping () -> FakeSettingsStore = { FakeSettingsStore() }
    ) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let palette = Palette(theme: theme)
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            // Real (unstarted) terminal views with sample output matching the window's status, as `mw-*` (brief 43
            // Peer 6 item 3: the panel was blank).
            let output = SampleTerminalOutput()
            let status = ProjectRailFixture.currentStatus
            let project = SnapshotProject(
                gitResult: .success(status),
                sessions: output.sessions(titles: SnapshotSessions.threeTabTitles)
            )
            project.fixture.store.set(theme, for: AppSettings.appTheme) // Read when the workspace is built.
            let workspace = try #require(await project.open())
            let fixture = ProjectRailFixture(settings: settings())
            await fixture.pollOnce()
            let content = ProjectWindowContent(viewModel: workspace)
                .environment(\.projectRail, fixture.rail)
                .environment(\.palette, palette)
                .tint(palette.accent)
            let window = SnapshotRenderer.window(with: content, appearance: appearance, size: size)
            await project.expandPackages(in: workspace)
            await SnapshotSessions.openTabs(2, in: workspace.terminal)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(matching: status)
            try await SnapshotRenderer.render(
                window, name: name, appearance: appearanceName, in: directory,
                terminalViews: output.realSessions.compactMap { $0.view as? NSView }
            )
            workspace.terminal.terminateAll()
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
            size: NSSize(width: Layout.windowMinWidth.base, height: Layout.windowMinHeight.base)
        )
    }

    /// High Contrast: the darker avatar fills (white initials 7:1, brief 28 fix round 2).
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func highContrastWindowWithRail() async throws {
        try await renderWindow("rail-window-hc", size: SnapshotRenderer.windowSize, theme: .highContrast)
    }

    // MARK: Brief 28b

    private static func expandedSettings() -> FakeSettingsStore {
        let settings = FakeSettingsStore()
        settings.set(true, for: AppSettings.projectRailIsExpanded)
        return settings
    }

    /// The expanded rail (render 03): header, rows with second lines and trailing glyphs, expanded footer.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func expandedWindowWithRail() async throws {
        try await renderWindow("rail-expanded", size: SnapshotRenderer.windowSize, settings: Self.expandedSettings)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func expandedHighContrastWindowWithRail() async throws {
        try await renderWindow(
            "rail-expanded-hc", size: SnapshotRenderer.windowSize, theme: .highContrast, settings: Self.expandedSettings
        )
    }

    /// At the expanded rail's window minimum (fix round 1: `ProjectRailViewModel.windowMinWidth`, 880 pt).
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func expandedMinimumWindowWithRail() async throws {
        let fixture = ProjectRailFixture(settings: Self.expandedSettings())
        let minimumWidth = fixture.rail.windowMinWidth(at: .medium)
        fixture.stop()
        try await renderWindow(
            "rail-expanded-min",
            size: NSSize(width: minimumWidth, height: Layout.windowMinHeight.base),
            settings: Self.expandedSettings
        )
    }

    /// The current project overridden to Fern and maple-web to Graphite, collapsed and expanded side by side windows.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func colorOverride() async throws {
        let overrides = {
            let settings = FakeSettingsStore()
            var colors = ProjectRailColorOverrides()
            colors.setColor(.fern, for: SnapshotProject.root)
            colors.setColor(.graphite, for: ProjectRailFixture.others[0])
            settings.set(colors, for: AppSettings.projectRailAvatarColors)
            return settings
        }
        try await renderWindow("rail-color-override", size: SnapshotRenderer.windowSize, settings: overrides)
    }

    /// The insertion line at slot 2 (between the second and third tile), collapsed and expanded.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func draggingInsertionLine() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (name, expanded) in [("rail-dragging", false), ("rail-dragging-expanded", true)] {
            let fixture = ProjectRailFixture(settings: expanded ? Self.expandedSettings() : FakeSettingsStore())
            await fixture.pollOnce()
            for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
                let rail = ProjectRailView(
                    viewModel: fixture.rail, current: SnapshotProject.root, errors: nil, dropSlot: Self.dragSlot
                )
                .frame(width: fixture.rail.railWidth(at: .medium))
                .background(Palette(theme: .kiteSky).shellBackground)
                let size = NSSize(width: Layout.projectRailExpandedWidth.base, height: Self.draggingHeight)
                let window = SnapshotRenderer.window(with: rail, appearance: appearance, size: size)
                try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
                window.close()
            }
            fixture.stop()
        }
    }

    private static let dragSlot = 2
    /// Tall enough for the six tiles, the header and the footer without scrolling.
    private static let draggingHeight: CGFloat = 460

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func popovers() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let fixture = ProjectRailFixture()
        await fixture.pollOnce()
        let items = fixture.rail.items
        let size = NSSize(width: Layout.projectRailPopoverWidth.base, height: Self.popoverHeight)
        for (name, index) in [("rail-popover-active", 0), ("rail-popover-other", 1)] {
            for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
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
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let rail = ProjectRailView(viewModel: fixture.rail, current: SnapshotProject.root, errors: nil)
                .frame(width: Layout.projectRailWidth.base)
                .background(Palette(theme: .kiteSky).shellBackground)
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
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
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
            .background(palette.shellBackground)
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

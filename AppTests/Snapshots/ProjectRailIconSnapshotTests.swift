import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`) for the project icons (ADR 2026-11-30
/// project-rail-shows-the-project-icon): files `railicon-<view>-<size>-<language>-<light|dark>`. The rail with a mix of
/// projects with icons (an opaque app icon with the bell badge, a transparent round mark, a dark transparent glyph) and
/// without, collapsed and expanded; the popover of an icon tile; the project switcher in the window with icon and
/// initials rows. Reduced matrix: small or Medium in English and light, Extra Large in Vietnamese and dark.
@MainActor
struct ProjectRailIconSnapshotTests {
    private static let sizes: [UITextSize] = [.small, .extraLarge]
    private static let languages = ["en", "vi"]
    private static let baseHeight: CGFloat = 460

    private static func cells() -> [(size: UITextSize, language: String, appearance: RenderMatrix.Appearance)] {
        let matrix = RenderMatrix(suite: Self.self)
        return matrix.pairs(sizes, languages).flatMap { size, language in
            matrix.with(size: size, in: sizes).with(language: language, in: languages).appearances().map {
                (size, language, $0)
            }
        }
    }

    private static func fixture(expanded: Bool) async -> ProjectRailFixture {
        let settings = FakeSettingsStore()
        settings.set(expanded, for: AppSettings.projectRailIsExpanded)
        let fixture = ProjectRailFixture(settings: settings)
        for url in [SnapshotProject.root, ProjectRailFixture.others[1]] {
            let snapshot = fixture.source.railSnapshot(for: url)
            fixture.source.snapshots[url] = ProjectRailSnapshot(
                branch: snapshot?.branch, changedFileCount: snapshot?.changedFileCount ?? 0, hasBellMark: true
            )
        }
        await fixture.pollOnce()
        return fixture
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func railWithIcons() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let icons = await ProjectIconRenderFixture.store()
        let palette = Palette(theme: .kiteSky)
        for (name, expanded) in [("collapsed", false), ("expanded", true)] {
            let fixture = await Self.fixture(expanded: expanded)
            for cell in Self.cells() {
                let scale = cell.size.scale
                let rail = ProjectRailView(viewModel: fixture.rail, current: SnapshotProject.root, errors: nil)
                    .frame(width: fixture.rail.railWidth(at: scale))
                    .background(palette.shellBackground)
                    .environment(\.palette, palette)
                    .environment(\.uiScale, scale)
                    .environment(\.locale, Locale(identifier: cell.language))
                    .environment(\.projectIcons, icons)
                let size = NSSize(
                    width: fixture.rail.railWidth(at: scale), height: (Self.baseHeight * scale.factor).rounded()
                )
                let window = SnapshotRenderer.window(with: rail, appearance: cell.appearance.appearance, size: size)
                try await SnapshotRenderer.render(
                    window, name: "railicon-\(name)-\(cell.size.rawValue)-\(cell.language)",
                    appearance: cell.appearance.name, in: directory
                )
                window.close()
            }
            fixture.stop()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func popoverOfAnIconTile() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let icons = await ProjectIconRenderFixture.store()
        let fixture = ProjectRailFixture()
        await fixture.pollOnce()
        let item = try #require(fixture.rail.items.first)
        for cell in Self.cells() {
            let scale = cell.size.scale
            let content = ProjectRailPopoverView(
                item: item, isCurrent: true, shortcutSlot: fixture.rail.shortcutIndex(of: item.url)
            )
            .background(.background)
            .environment(\.uiScale, scale)
            .environment(\.locale, Locale(identifier: cell.language))
            .environment(\.projectIcons, icons)
            let size = NSSize(
                width: scale.length(Layout.projectRailPopoverWidth), height: (Self.popoverHeight * scale.factor)
                    .rounded()
            )
            let window = SnapshotRenderer.window(with: content, appearance: cell.appearance.appearance, size: size)
            try await SnapshotRenderer.render(
                window, name: "railicon-popover-\(cell.size.rawValue)-\(cell.language)",
                appearance: cell.appearance.name, in: directory
            )
            window.close()
        }
        fixture.stop()
    }

    private static let popoverHeight: CGFloat = 200

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func switcherWithIcons() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let icons = await ProjectIconRenderFixture.store()
        for cell in Self.cells() {
            let rendered = try await ProjectSwitcherRender.window(
                textSize: cell.size, appearance: cell.appearance.appearance, theme: .kiteSky, locale: cell.language,
                icons: icons
            )
            rendered.present()
            try await SnapshotRenderer.render(
                rendered.window, name: "railicon-switcher-\(cell.size.rawValue)-\(cell.language)",
                appearance: cell.appearance.name, in: directory
            )
            await rendered.close()
        }
    }
}

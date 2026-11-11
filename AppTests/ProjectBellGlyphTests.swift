import CoreKit
import Foundation
@testable import Kite
import Testing

/// FR-PRJ-10's bell outside the tile (brief 43 B1): a background project's terminal bell in the same window shows in
/// its expanded rail row's glyphs and its project switcher row, and showing the project clears both. The tile's badge
/// is covered by `ProjectWindowHooksTests`; the row glyphs and the switcher are built here from the same registry
/// snapshot the rail polls.
@MainActor
struct ProjectBellGlyphTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow

    /// Harbor (first session) in the background, meadow (second session) active, both in one window.
    private func twoProjects(
        _ sessions: [FakeTerminalSession]
    ) async throws -> (ProjectWindowsFixture, ProjectWindowID) {
        let fixture = ProjectWindowsFixture(sessions: sessions)
        let id = fixture.window([harbor, meadow])
        _ = try #require(fixture.workspace(harbor))
        _ = try #require(fixture.workspace(meadow))
        await fixture.startTerminal(harbor)
        await fixture.startTerminal(meadow)
        fixture.hooks(id).applyVisibility()
        return (fixture, id)
    }

    private func item(_ fixture: ProjectWindowsFixture, _ url: URL) -> ProjectRailItem? {
        fixture.workspaces.railSnapshot(for: url).map {
            ProjectRailItem(
                url: url, snapshot: $0, terminal: ProjectTerminalStatus(isTerminalRunning: false, claude: .none)
            )
        }
    }

    /// The glyphs of `url`'s project switcher row, with meadow's window showing the card.
    private func switcherGlyphs(_ fixture: ProjectWindowsFixture, _ url: URL, current: URL) -> [ProjectRailGlyph] {
        let open = [harbor, meadow].compactMap { item(fixture, $0) }
        let rows = ProjectSwitcherList.sections(
            open: open, recents: [], current: current, activation: ProjectActivationOrder(), query: ""
        ).flatMap(\.rows)
        guard let row = rows.first(where: { $0.url == url }), let openItem = row.openItem else {
            return []
        }
        return ProjectRailGlyph.glyphs(for: openItem)
    }

    @Test func aBackgroundBellShowsInTheRowGlyphsAndTheSwitcherRow() async throws {
        let sessions = [FakeTerminalSession(), FakeTerminalSession()]
        let (fixture, _) = try await twoProjects(sessions)
        sessions[0].onBell?()
        let harborItem = try #require(item(fixture, harbor))
        #expect(ProjectRailGlyph.glyphs(for: harborItem).contains(.bell))
        #expect(switcherGlyphs(fixture, harbor, current: meadow).contains(.bell))
        #expect(!switcherGlyphs(fixture, meadow, current: meadow).contains(.bell))
        fixture.close()
    }

    @Test func showingTheProjectClearsTheRowGlyphAndTheSwitcherRow() async throws {
        let sessions = [FakeTerminalSession(), FakeTerminalSession()]
        let (fixture, id) = try await twoProjects(sessions)
        sessions[0].onBell?()
        fixture.windows.activate(harbor, in: id)
        fixture.hooks(id).applyVisibility()
        let harborItem = try #require(item(fixture, harbor))
        #expect(!ProjectRailGlyph.glyphs(for: harborItem).contains(.bell))
        #expect(!switcherGlyphs(fixture, harbor, current: harbor).contains(.bell))
        fixture.close()
    }
}

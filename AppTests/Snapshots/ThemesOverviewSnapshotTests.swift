import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`): `themes-overview-light.png` and `themes-overview-dark.png`, one sheet per
/// appearance with the six themes in a 3 × 2 grid. Each cell is the real project window (Files with a selected row
/// and git badges, a terminal with REAL Kite terminal views fed `ClaudeCodeSampleOutput`) in that theme, captioned with
/// the theme's English name. Fakes only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ThemesOverviewSnapshotTests {
    private static let tabTitles = ["claude — Kite", "zsh — Packages"]
    /// A 2× capture drawn at half its pixel size: the window at 100 % of its size in points.
    private static let cellScale: CGFloat = 0.5
    /// Windows per row of the sheet (3 × 2).
    private static let sheetColumns = 3

    private var sampleStatus: GitRepositoryStatus {
        GitStatusFactory.status(aheadBehind: GitAheadBehind(ahead: 2, behind: 1), root: SnapshotProject.root)
    }

    /// `theme`'s terminal background in `appearance` (see `SnapshotRenderer.render(backdrop:)`).
    private static func backdrop(_ theme: ThemeID, _ appearance: NSAppearance.Name) -> CGColor {
        var color = KiteTheme.nsColor(.terminalBackground, theme: theme).cgColor
        (NSAppearance(named: appearance) ?? NSAppearance.currentDrawing()).performAsCurrentDrawingAppearance {
            color = KiteTheme.nsColor(.terminalBackground, theme: theme).cgColor
        }
        return color
    }

    private static func englishName(_ theme: ThemeID) throws -> String {
        try LocalizationBundle.bundle(for: "en")
            .localizedString(forKey: "theme.name.\(theme.rawValue)", value: nil, table: ThemeID.nameTable)
    }

    /// The project window in `theme` (app and terminal), captured.
    private func capture(
        _ theme: ThemeID, appearance: NSAppearance.Name, snapshot: String
    ) async throws -> NSBitmapImageRep? {
        let output = SampleTerminalOutput()
        let project = SnapshotProject(
            gitResult: .success(sampleStatus),
            sessions: output.sessions(titles: Self.tabTitles)
        )
        project.fixture.store.set(theme, for: AppSettings.appTheme) // Read when the workspace is built.
        guard let workspace = await project.open() else {
            Issue.record("Project did not open")
            return nil
        }
        let palette = Palette(theme: theme)
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: workspace).environment(\.palette, palette).tint(palette.accent),
            appearance: appearance
        )
        await SnapshotSessions.openTabs(Self.tabTitles.count, in: workspace.terminal)
        await project.expandPackages(in: workspace)
        await workspace.select(SnapshotProject.selectedFile).value
        #expect(await Poll.until { workspace.branchLine != nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime) // Let the terminal views take their size.
        output.feedSample(ClaudeCodeSampleOutput.sessionText)
        let image = try await SnapshotRenderer.capture(
            window, snapshot: snapshot, backdrop: Self.backdrop(theme, appearance),
            // Drawn from their own captures: the window's pass drew them upside down (RV-REL).
            terminalViews: output.realSessions.compactMap { $0.view as? NSView }
        )
        await project.close()
        window.close()
        return image
    }

    @Test func themesOverview() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        // Always full (`RenderMatrix.alwaysFullSuites`): the sheet compares the six themes.
        let matrix = RenderMatrix(suite: Self.self)
        for (appearanceName, appearance) in matrix.appearances() {
            var cells: [SnapshotSheet.Cell] = []
            for theme in matrix.themes(ThemeID.allCases) {
                let snapshot = "themes-overview-\(theme.rawValue)-\(appearanceName)"
                let image = try #require(try await capture(theme, appearance: appearance, snapshot: snapshot))
                let caption = try Self.englishName(theme)
                cells.append(SnapshotSheet.Cell(image: image, caption: caption))
            }
            let sheet = SnapshotSheet(columns: Self.sheetColumns, scale: Self.cellScale, appearance: appearance)
            let image = try #require(sheet.compose(cells))
            try SnapshotRenderer.write(image, to: directory.appending(path: "themes-overview-\(appearanceName).png"))
        }
    }
}

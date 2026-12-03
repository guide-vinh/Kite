import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), G3-B: the sessions board's card over a project window ("harbor", a
/// repository on main, as its rows say), with the fixture's 7 agent tabs in 3 projects (`SessionsBoardFixture`), as
/// `g3b-card-<state>-kiteSky-<size>-<light|dark>.png`:
/// - `list` in two variants, `kiteSky-medium-light` (the third row selected, reviewable: ⌘↩ Review in the footer) and
///   `kiteSky-extraLarge-dark` (the last row, field-notes, selected: scrolled into view, its reason under the list);
/// - `empty` (no AI session) in `kiteSky-medium-light`.
/// Every working row has a known percentage: a turning ring (unknown percentage) never lets a popup's frames settle
/// (`SnapshotRenderer.stableFrame`). Fakes only (no shell starts).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
final class SessionsBoardSnapshotTests {
    enum State: String, Sendable {
        case list, empty
    }

    /// (state, size, appearance, how many rows down the selection moves; `nil`: to the last row).
    nonisolated static let variants: [(State, UITextSize, String, Int?)] = [
        (.list, .medium, "light", 2), (.list, .extraLarge, "dark", nil), (.empty, .medium, "light", 0),
    ]

    private let base: URL
    private let project: URL

    init() throws {
        base = FileManager.default.temporaryDirectory
            .appending(path: "kite-sessions-board-snapshots-" + UUID().uuidString, directoryHint: .isDirectory)
        project = base.appending(path: "harbor", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
    }

    deinit {
        // Best-effort cleanup of the test's own temporary folder; a leftover there harms nothing.
        try? FileManager.default.removeItem(at: base)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func card() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (state, size, appearanceName, moves) in Self.variants {
            try await render(state, size: size, appearanceName: appearanceName, moves: moves, in: directory)
        }
    }

    private func render(
        _ state: State, size: UITextSize, appearanceName: String, moves: Int?, in directory: URL
    ) async throws {
        let fixture = WorkspaceFixture(gitResult: .success(GitStatusFactory.status(root: project)))
        let board = SessionsBoardFixture(empty: state == .empty).board
        let workspace = fixture.makeWorkspace(project: project)
        await workspace.environmentLoader.load()
        Task { await workspace.start() } // Reads the git status (the branch line); ends when the workspace closes.
        #expect(await Poll.until { workspace.branchLine != nil })
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: workspace)
                .appTheme(TextSizeSnapshotTests.theme(size, store: fixture.store))
                .environment(\.sessionsBoard, board)
                .environment(\.locale, Locale(identifier: "en")),
            appearance: appearanceName == "dark" ? .darkAqua : .aqua
        )
        let card = workspace.sessionsBoardCard
        let rows = board.rows
        card.toggle(rows: rows)
        for _ in 0 ..< (moves ?? rows.count) {
            card.move(.down, in: rows)
        }
        try await SnapshotRenderer.render(
            window, name: "g3b-card-\(state.rawValue)-kiteSky-\(size.rawValue)", appearance: appearanceName,
            in: directory
        )
        window.close()
        workspace.close()
    }
}

import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), G3-B phase 1: the two prototype forms of the sessions board over a project
/// window, with the fixture's 7 agent tabs in 3 projects (`SessionsBoardFixture`), in exactly two variants,
/// `kiteSky-medium-light` and `kiteSky-extraLarge-dark`, as `g3b-<formA|formB>-kiteSky-<size>-<light|dark>.png`:
/// - `formA`: the sidebar on its fourth segment, Sessions, at that size's narrowest sidebar;
/// - `formB`: the card over the window (the sidebar on Files, at its default width).
/// Fakes only (no shell starts).
@MainActor
final class SessionsBoardSnapshotTests {
    enum Form: String, CaseIterable, Sendable {
        case formA, formB
    }

    /// The two variants: (size, appearance name).
    nonisolated static let variants: [(UITextSize, String)] = [(.medium, "light"), (.extraLarge, "dark")]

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

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: Form.allCases)
    func board(form: Form) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (size, appearanceName) in Self.variants {
            try await render(form, size: size, appearanceName: appearanceName, in: directory)
        }
    }

    private func render(_ form: Form, size: UITextSize, appearanceName: String, in directory: URL) async throws {
        let fixture = WorkspaceFixture()
        let board = SessionsBoardFixture().board
        fixture.store.set(form == .formA ? SidebarTab.sessions : .files, for: AppSettings.sidebarToolWindow)
        if form == .formA {
            // The narrowest sidebar: the Medium minimum, clamped up to the size's own minimum when the window opens.
            fixture.store.set(Layout.sidebarMinWidth, for: AppSettings.sidebarWidth)
        }
        let workspace = fixture.makeWorkspace(project: project)
        await workspace.environmentLoader.load()
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: workspace)
                .appTheme(TextSizeSnapshotTests.theme(size, store: fixture.store))
                .environment(\.sessionsBoard, board)
                .environment(\.locale, Locale(identifier: "en")),
            appearance: appearanceName == "dark" ? .darkAqua : .aqua
        )
        if form == .formB {
            workspace.sessionsBoardCard.present()
        }
        try await SnapshotRenderer.render(
            window, name: "g3b-\(form.rawValue)-kiteSky-\(size.rawValue)", appearance: appearanceName, in: directory
        )
        window.close()
        workspace.close()
    }
}

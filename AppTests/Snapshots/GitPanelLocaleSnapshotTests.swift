import AppKit
import CoreKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), VIGIT: the git panel's code-built labels in English and Vietnamese,
/// light and dark, in the real window while the process runs in English: the section headers and "Amending", the amend
/// card, the success toast, the ready commit button with its ⌘↩ cap (VIPOLISH2), the discard card and the branch
/// popup's rows and create row. Files: `locale-<shot>-<en|vi>-<light|dark>.png`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct GitPanelLocaleSnapshotTests {
    enum Shot: String, CaseIterable, Sendable {
        case amendOn = "amend-on", amendConfirm = "amend-confirm", success, ready, discard, branchCreate = "branch-create"
    }

    private static let languages = ["en", "vi"]

    /// Each language in light and dark with `KITE_RENDER_FULL`; the reduced matrix keeps English light and Vietnamese
    /// dark, and the audit Vietnamese dark.
    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: Shot.allCases)
    func panel(_ shot: Shot) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for language in matrix.languages(Self.languages) {
            for (name, appearance) in matrix.with(language: language, in: Self.languages).appearances() {
                var options = BranchSnapshotWindow.Options(appearance: appearance)
                options.sidebarTab = .changes
                options.status = .success(GitChangesSample.all)
                options.localeIdentifier = language
                let window = try #require(await BranchSnapshotWindow(options))
                await prepare(window, for: shot)
                let file = "locale-\(shot.rawValue)-\(language)"
                try await SnapshotRenderer.render(window.window, name: file, appearance: name, in: directory)
                window.workspace.commit.cancelAmend()
                window.workspace.changes.cancelDiscard()
                await window.workspace.commit.waitUntilIdle()
                await window.close()
            }
        }
    }

    private func prepare(_ window: BranchSnapshotWindow, for shot: Shot) async {
        let commit = window.workspace.commit
        _ = await Poll.until { commit.isAvailable }
        switch shot {
        case .amendOn, .amendConfirm:
            commit.toggleAmend()
            _ = await Poll.until { commit.amendCard != nil }
            if shot == .amendOn {
                commit.confirmAmend()
            }
        case .success:
            commit.draft = "feat(git): branch popup"
            commit.commit()
            _ = await Poll.until { commit.success != nil }
        case .ready:
            commit.draft = "feat(git): branch popup"
            _ = await Poll.until { commit.canCommit }
        case .discard:
            let changes = window.workspace.changes
            changes.requestDiscard(changes.presentation?.rows(in: .unstaged) ?? [])
            await changes.waitUntilCountsLoad()
        case .branchCreate:
            await window.open()
            window.popup.query = "fix"
        }
    }
}

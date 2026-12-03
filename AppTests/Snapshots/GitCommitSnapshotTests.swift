import AppKit
import CoreKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief 29B round 3: every state of the commit area in the real window.
/// Light and dark; Kite Sky, Paper, Fern; Medium and Extra Large; the sidebar at its default and its minimum width.
/// Files: `<shot>-<theme>-<size>[-narrow]-<light|dark>.png`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct GitCommitSnapshotTests {
    /// One state of the area.
    enum Shot: String, CaseIterable, Sendable {
        case empty, typed, warn = "length-51-72", over = "length-over-72"
        case amendOn = "amend-on", amendConfirm = "amend-confirm", amendConfirmNoUpstream = "amend-confirm-no-upstream"
        case amendDisabled = "amend-disabled", committing, success, mergePrefilled = "merge-prefilled"
        case identityHint = "identity-hint", hookShort = "hook-short", hookLong = "hook-long", clean
    }

    private typealias Sample = GitChangesSample

    private static let themes: [ThemeID] = [.kiteSky, .paper, .fern]
    nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static let shortOutput = """
    commit-msg: subject must be a Conventional Commit
      got:  "Update parser"
      want: type(scope): subject

    """
    private static let longOutput = (1 ... 40).map { "lint: line \($0) of what the hook printed, long enough to wrap" }
        .joined(separator: "\n")
    private static let identityOutput = """
    Author identity unknown

    *** Please tell me who you are.

    fatal: no email was given and auto-detection is disabled

    """

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: Shot.allCases)
    func area(_ shot: Shot) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(Self.themes) {
            for size in matrix.sizes(Self.sizes) {
                for isNarrow in [false, true] {
                    for (name, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                        var options = BranchSnapshotWindow.Options(theme: theme, size: size, appearance: appearance)
                        options.sidebarTab = .changes
                        options.status = .success(status(for: shot))
                        options.sidebarWidth = isNarrow ? Layout.sidebarMinWidth : nil
                        let window = try #require(await BranchSnapshotWindow(options))
                        await prepare(window, for: shot)
                        let file = "\(shot.rawValue)-\(theme.rawValue)-\(size.rawValue)\(isNarrow ? "-narrow" : "")"
                        try await SnapshotRenderer.render(window.window, name: file, appearance: name, in: directory)
                        window.workspace.commit.cancelAmend()
                        await window.project.fixture.commit.release()
                        await window.workspace.commit.waitUntilIdle()
                        await window.close()
                    }
                }
            }
        }
    }

    /// Vietnamese, for "Sửa commit cuối" on the toggle and the button: the window's `Text`s follow its locale.
    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: [Shot.empty, .amendOn, .committing])
    func vietnamese(_ shot: Shot) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for size in RenderMatrix(suite: Self.self).sizes(Self.sizes) { // Light and Vietnamese only: both sizes kept.
            for isNarrow in [false, true] {
                var options = BranchSnapshotWindow.Options(size: size)
                options.sidebarTab = .changes
                options.status = .success(status(for: shot))
                options.sidebarWidth = isNarrow ? Layout.sidebarMinWidth : nil
                options.localeIdentifier = "vi"
                let window = try #require(await BranchSnapshotWindow(options))
                await prepare(window, for: shot)
                let file = "vi-\(shot.rawValue)-\(size.rawValue)\(isNarrow ? "-narrow" : "")"
                try await SnapshotRenderer.render(window.window, name: file, appearance: "light", in: directory)
                await window.project.fixture.commit.release()
                await window.workspace.commit.waitUntilIdle()
                await window.close()
            }
        }
    }

    private func status(for shot: Shot) -> GitRepositoryStatus {
        switch shot {
        case .clean: Sample.clean
        case .amendDisabled: Sample.pushed
        case .amendConfirmNoUpstream: Sample.noUpstream
        case .mergePrefilled: Sample.merge
        default: Sample.all
        }
    }

    private func prepare(_ window: BranchSnapshotWindow, for shot: Shot) async {
        let commit = window.workspace.commit
        let service = window.project.fixture.commit
        _ = await Poll.until { commit.isAvailable }
        switch shot {
        case .empty, .clean: break
        case .typed:
            commit.draft = "Count words by trimmed length"
            commit.requestFocus()
        case .warn:
            commit.draft = "Count words by trimmed length and cache the longest one for the sidebar"
        case .over:
            commit.draft = "Count words by trimmed length and cache the longest one for the sidebar and more\n\nBody."
        case .amendOn, .amendConfirm, .amendConfirmNoUpstream, .amendDisabled, .mergePrefilled:
            await prepareAmendOrMerge(window, for: shot)
        case .committing:
            await service.hold()
            commit.draft = "Count words by trimmed length"
            commit.commit()
            _ = await Poll.until { commit.isCommitting }
        case .success:
            commit.draft = "feat(git): branch popup"
            commit.commit()
            _ = await Poll.until { commit.success != nil }
        case .identityHint:
            await fail(window, output: Self.identityOutput, hasIdentity: false)
        case .hookShort:
            await fail(window, output: Self.shortOutput, hasIdentity: true)
        case .hookLong:
            await fail(window, output: Self.longOutput, hasIdentity: true)
        }
    }

    private func prepareAmendOrMerge(_ window: BranchSnapshotWindow, for shot: Shot) async {
        let commit = window.workspace.commit
        switch shot {
        case .amendConfirm, .amendConfirmNoUpstream, .amendOn:
            commit.toggleAmend()
            _ = await Poll.until { commit.amendCard != nil }
            if shot == .amendOn {
                commit.confirmAmend()
            }
        case .mergePrefilled:
            await window.project.fixture.commit.setMergeMessage(.success("Merge branch 'release/2.4' into main"))
            commit.hasSeenMerge = false
            window.workspace.git.requestRefresh()
            await window.workspace.git.waitUntilIdle()
            _ = await Poll.until { !commit.draft.isEmpty }
        default:
            break
        }
    }

    private func fail(_ window: BranchSnapshotWindow, output: String, hasIdentity: Bool) async {
        let commit = window.workspace.commit
        await window.project.fixture.commit.setFailure(.commitFailed(output: output))
        await window.project.fixture.commit.setIdentity(.success(hasIdentity))
        commit.draft = "Update parser"
        commit.commit()
        _ = await Poll.until { commit.failure != nil }
    }
}

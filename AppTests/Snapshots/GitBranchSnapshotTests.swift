import AppKit
import CoreKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief 29B round 1: every branch button state (G01), and the popup and
/// switch cards (G02–G04), in the real window at 1440 × 900 with a real sidebar. Kite Sky, light and dark, Medium and
/// Extra Large; Paper and Fern too for the list and the refused card. Files: `<shot>-<theme>-<size>-<light|dark>.png`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct GitBranchSnapshotTests {
    /// One state of the button (G01).
    enum ButtonShot: String, CaseIterable, Sendable {
        case rest, hover, pressed, open, focus, detached, unborn, merging, rebasing
        case notARepository = "not-a-repository"
        case inactive, switching
        case narrowRest = "narrow-rest", narrowMerging = "narrow-merging", narrowDetached = "narrow-detached"
        case narrowRebasing = "narrow-rebasing", narrowUnborn = "narrow-unborn"
    }

    /// One state of the popup (G02–G04).
    enum PopupShot: String, CaseIterable, Sendable {
        case list, filter, create, validation, refDirectory = "ref-directory", empty, error, loading
        case listCurrentSelected = "list-current-selected"
        case progress, refused, failed, stash
        case merging
    }

    private static let sizes: [UITextSize] = [.medium, .extraLarge]

    private func render(
        _ name: String,
        options: BranchSnapshotWindow.Options,
        in directory: URL,
        prepare: @MainActor (BranchSnapshotWindow) async -> Void
    ) async throws {
        let shot = try #require(await BranchSnapshotWindow(options))
        await prepare(shot)
        let appearance = options.appearance == .aqua ? "light" : "dark"
        let file = "\(name)-\(options.theme.rawValue)-\(options.size.rawValue)"
        try await SnapshotRenderer.render(shot.window, name: file, appearance: appearance, in: directory)
        await shot.close()
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: ButtonShot.allCases)
    func button(_ shot: ButtonShot) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for (_, appearance) in matrix.appearances() {
            for size in matrix.with(appearance: appearance).sizes(Self.sizes) {
                var options = BranchSnapshotWindow.Options(size: size, appearance: appearance)
                configure(&options, for: shot)
                try await render("button-\(shot.rawValue)", options: options, in: directory) { window in
                    await prepare(window, for: shot)
                }
            }
        }
    }

    private func configure(_ options: inout BranchSnapshotWindow.Options, for shot: ButtonShot) {
        typealias Window = BranchSnapshotWindow
        let feature = GitHead.branch(name: "feature/project-rail", oid: "1a2b3c4d5e6f")
        if shot.rawValue.hasPrefix("narrow") {
            options.sidebarWidth = Layout.sidebarMinWidth
        }
        switch shot {
        case .hover: options.plate = .hover
        case .pressed: options.plate = .pressed
        case .focus: options.plate = .focused
        case .detached, .narrowDetached: options.status = .success(Window.status(head: .detached(oid: "1a2b3c4d5e6f")))
        case .unborn, .narrowUnborn: options.status = .success(Window.status(head: .unborn(name: "main")))
        case .merging, .narrowMerging: options.status = .success(Window.status(head: feature, operation: .merging))
        case .rebasing, .narrowRebasing:
            options.status = .success(Window.status(head: .detached(oid: "9c1d2e3f4a5b"), operation: .rebasing))
        case .notARepository: options.status = .failure(.notARepository)
        case .inactive: options.isInactive = true
        case .rest, .open, .switching, .narrowRest: break
        }
    }

    private func prepare(_ window: BranchSnapshotWindow, for shot: ButtonShot) async {
        switch shot {
        case .open:
            await window.open()
        case .switching:
            await window.open()
            window.service.hold(commands: true)
            window.popup.confirm()
            _ = await Poll.until { window.popup.flow.phase.showsProgress }
        default:
            break
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: PopupShot.allCases)
    func popup(_ shot: PopupShot) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for (_, appearance) in matrix.appearances() {
            for size in matrix.with(appearance: appearance).sizes(Self.sizes) {
                var options = BranchSnapshotWindow.Options(size: size, appearance: appearance)
                if shot == .merging {
                    options.status = .success(BranchSnapshotWindow.status(
                        head: .branch(name: "feature/project-rail", oid: "1a2b3c4d5e6f"), operation: .merging
                    ))
                }
                try await render("popup-\(shot.rawValue)", options: options, in: directory) { window in
                    await prepare(window, for: shot)
                }
            }
        }
    }

    /// Paper and Fern: the list and the refused card.
    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: GitBranchSnapshotTests.self).themes([.paper, .fern])
    )
    func otherThemes(_ theme: ThemeID) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for (_, appearance) in matrix.appearances() {
            for size in matrix.with(appearance: appearance).sizes(Self.sizes) {
                for shot in [PopupShot.list, .refused] {
                    let options = BranchSnapshotWindow.Options(theme: theme, size: size, appearance: appearance)
                    try await render("popup-\(shot.rawValue)", options: options, in: directory) { window in
                        await prepare(window, for: shot)
                    }
                }
            }
        }
    }

    private func prepare(_ window: BranchSnapshotWindow, for shot: PopupShot) async {
        let popup = window.popup
        switch shot {
        case .list, .merging:
            await window.open()
        case .listCurrentSelected:
            await window.open()
            popup.moveSelection(by: -1)
        case .filter:
            await window.open()
            popup.query = "fix/di"
        case .create:
            await window.open()
            popup.query = "feature/branch-popup"
        case .validation:
            await window.open()
            popup.query = "my new branch"
        case .refDirectory:
            await window.open()
            popup.query = "fix"
        case .empty:
            await window.open()
            popup.query = "relase"
        case .error:
            window.service.setBranches(.failure(.commandFailed(exitCode: 128)))
            await window.open()
        case .loading:
            window.service.hold(branches: true)
            // The popup reads the button's frame once, at `present()`: wait until the button is in the window.
            #expect(await Poll.until { popup.buttonFrameProvider?().map { !$0.isEmpty } ?? false })
            popup.present()
            _ = await Poll.until { popup.loading == .loading(showsSkeleton: true) }
        case .progress:
            window.service.hold(commands: true)
            await window.open()
            popup.confirm()
            _ = await Poll.until { popup.flow.phase.showsProgress }
        case .refused, .failed, .stash:
            await prepareFailure(window, for: shot)
        }
    }

    private func prepareFailure(_ window: BranchSnapshotWindow, for shot: PopupShot) async {
        let conflict = GitError.wouldOverwrite(files: ["Packages/EditorKit/Sources/WordCounter.swift", "project.yml"])
        let output = "error: Unable to create '/Developer/Kite/.git/index.lock': File exists.\n\nAnother git process seems "
            + "to be running in this repository."
        window.service.setSwitchFailure(shot == .failed ? .switchFailed(output: output) : conflict)
        await window.open()
        window.popup.confirm()
        await window.popup.waitUntilOperationEnds()
        if shot == .stash {
            window.popup.requestStash()
        }
    }
}

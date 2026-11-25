import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI

/// The real project window at 1440 × 900 with a real sidebar and rail, over a fake branch service, for the branch
/// button and popup evidence (`GitBranchSnapshotTests`).
@MainActor
struct BranchSnapshotWindow {
    /// What the window shows besides the workspace.
    struct Options {
        var theme = ThemeID.kiteSky
        var size = UITextSize.medium
        var appearance = NSAppearance.Name.aqua
        var status: Result<GitRepositoryStatus, GitError> = .success(BranchSnapshotWindow.featureStatus)
        var plate: BranchButtonPlateState?
        var isInactive = false
        /// The sidebar's width; `nil`: the default.
        var sidebarWidth: Double?
        var fitProbe: BranchLineFitProbe?
        /// The sidebar's tool window; `nil`: the default.
        var sidebarTab: SidebarTab?
        /// The Changes row shown as hovered.
        var hoverRow: GitChangeRowID?
        /// The row action shown as pressed.
        var pressedAction: GitChangeRowAction?
        var rowFitProbe: GitChangeRowFitProbe?
        var sectionHeaderProbe: GitSectionHeaderProbe?
        /// The window's content size; `nil`: `windowSize`.
        var contentSize: NSSize?
        var cardProbe: PopupCardFrameProbe?
        var fadeProbe: CommitOutputFadeProbe?
        var controlProbe: CommitControlProbe?
        var localeIdentifier = "en"
        /// The branches the fake lists; `nil`: `branches`.
        var branches: [GitBranch]?
        /// The terminal's sessions; `nil`: three blank tabs.
        var sessions: [FakeTerminalSession]?
        /// File facts the fake project serves besides its own.
        var extraInfos: [URL: FileInfo] = [:]
        /// The project is a linked worktree with this base ("Against <base>", G5-C); `nil`: not a worktree.
        var worktreeBase: GitWorktreeBase?
    }

    static let windowSize = NSSize(width: 1440, height: 900)
    /// The commit spinner and the progress bar stand still at this phase, so a render shows the same frame each time
    /// (the app runs them on the wall clock).
    static let motionClock = MotionClock.pinned(phase: 0.25)

    /// The design's sample: `feature/project-rail`, ↑2 ↓1, two changed files.
    nonisolated static var featureStatus: GitRepositoryStatus {
        status(head: .branch(name: "feature/project-rail", oid: "1a2b3c4d5e6f"))
    }

    nonisolated static func status(head: GitHead, operation: GitOperation = .none) -> GitRepositoryStatus {
        var aheadBehind: GitAheadBehind?
        if case .branch = head {
            aheadBehind = GitAheadBehind(ahead: 2, behind: 1)
        }
        return GitStatusFactory.status(
            head: head, aheadBehind: aheadBehind,
            changes: [
                GitStatusFactory.change("Packages/EditorKit/Sources/WordCounter.swift", worktree: .modified),
                GitStatusFactory.change("project.yml", worktree: .modified),
            ],
            operation: operation, root: SnapshotProject.root
        )
    }

    /// The moment the branch renders are dated from, 2026-11-06 15:00 UTC. Fixed, with `clock`, so a render made on
    /// another day or in another time zone shows the same date cells.
    nonisolated static let fixedNow = Date(timeIntervalSince1970: 1_793_977_200)

    /// What the popup's relative dates read in these renders: `fixedNow` on a Gregorian calendar in UTC.
    static var clock: BranchPopupClock {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .gmt
        return BranchPopupClock(now: { fixedNow }, calendar: calendar)
    }

    /// The design's list, most recent commit first.
    static var branches: [GitBranch] {
        let samples: [(String, String, TimeInterval)] = [
            ("feature/project-rail", "feat(rail): active plate on glass", 120),
            ("main", "docs(decisions): batch merge of terminal T2B/T4/T5", 3900),
            ("release/2.4", "chore: bump marketing version to 2.4", 86400 * 1.2),
            ("fix/terminal-focus-report", "fix(terminal): report focus on resign key", 86400 * 2.2),
            ("experiment/diff-split-view", "wip: split diff", 86400 * 8),
            ("fix/diff-gutter", "fix(diff): gutter bar width", 86400 * 40),
        ]
        return samples.map { name, subject, age in
            GitBranch(
                name: name, isCurrent: name == "feature/project-rail", upstream: nil,
                lastCommitDate: fixedNow.addingTimeInterval(-age), subject: subject, shortOID: "a1b2c3d"
            )
        }
    }

    let project: SnapshotProject
    let workspace: WorkspaceViewModel
    let window: NSWindow
    private let rail: ProjectRailFixture

    var popup: BranchPopupViewModel {
        workspace.branchPopup
    }

    var service: FakeBranchService {
        project.fixture.branches
    }

    init?(_ options: Options) async {
        project = SnapshotProject(
            gitResult: options.status,
            sessions: options.sessions ?? SnapshotSessions.threeTabs(),
            extraInfos: options.extraInfos,
            branchClock: Self.clock
        )
        project.fixture.branches.setBranches(.success(options.branches ?? Self.branches))
        project.fixture.store.set(options.theme, for: AppSettings.appTheme)
        if let width = options.sidebarWidth {
            project.fixture.store.set(width, for: AppSettings.sidebarWidth)
        }
        if let tab = options.sidebarTab {
            project.fixture.store.set(tab, for: AppSettings.sidebarToolWindow)
        }
        await project.fixture.worktrees.script(base: .success(options.worktreeBase))
        guard let workspace = await project.open() else {
            return nil
        }
        self.workspace = workspace
        // The rail shows the window's own status (brief 43 Peer 5 item 2).
        switch options.status {
        case let .success(status): rail = ProjectRailFixture(state: .repository(status))
        case .failure: rail = ProjectRailFixture(state: .notARepository)
        }
        await rail.pollOnce()
        let store = FakeSettingsStore()
        store.set(options.theme, for: AppSettings.appTheme)
        store.set(options.size, for: AppSettings.uiTextSize)
        let settings = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        let content = ProjectWindowContent(viewModel: workspace)
            .environment(\.projectRail, rail.rail)
            .environment(\.branchButtonPlateOverride, options.plate)
            .environment(\.branchLineFitProbe, options.fitProbe)
            .environment(\.changesRowHoverOverride, options.hoverRow)
            .environment(\.changesRowPressedOverride, options.pressedAction)
            .environment(\.changesRowFitProbe, options.rowFitProbe)
            .environment(\.changesSectionHeaderProbe, options.sectionHeaderProbe)
            .environment(\.popupCardFrameProbe, options.cardProbe)
            .environment(\.commitOutputFadeProbe, options.fadeProbe)
            .environment(\.commitControlProbe, options.controlProbe)
            .environment(\.motionClock, Self.motionClock)
            .environment(\.controlActiveState, options.isInactive ? .inactive : .key)
            .environment(\.locale, Locale(identifier: options.localeIdentifier))
            .appTheme(settings)
        window = SnapshotRenderer.window(
            with: content, appearance: options.appearance, size: options.contentSize ?? Self.windowSize
        )
        _ = await Poll.until { workspace.branchLine != nil }
        await project.expandPackages(in: workspace)
        _ = await Poll.until { workspace.gitServices != nil && workspace.branchLine != nil }
    }

    /// Opens the popup and waits for its list. The popup reads the button's frame once, so the window settles first.
    func open() async {
        do {
            try await Task.sleep(for: SnapshotRenderer.settleTime)
        } catch {
            return // Cancelled: the test is ending.
        }
        popup.present()
        await popup.loadTask?.value
    }

    /// Selects `rows` as the list does, without opening a file: the fake project has no such files to show.
    func select(_ rows: Set<GitChangeRowID>) {
        workspace.changes.onOpen = nil
        workspace.changes.userSelected(rows)
    }

    func close() async {
        service.release()
        popup.close()
        rail.stop()
        await project.close()
        window.close()
    }
}

import AppKit
import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), Floating Glass round 3, as `fgR3-<sample>-<light|dark>.png`:
/// - the project window with the tree's status letters and terminal pills marked Claude (selected and not) next to a
///   running dot (items 5 and 6);
/// - the Welcome window with the recents' branch lines (item 5);
/// - the Settings switch and segmented control with the keyboard focus ring (item 7; the ring is drawn by Kite, so
///   `cacheDisplay` captures it).
/// Fakes only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct Round3SnapshotTests {
    private static let welcomeSize = NSSize(
        width: Layout.welcomeWindowWidth.base,
        height: Layout.contentFrameHeight(windowHeight: Layout.welcomeWindowHeight.base)
    )
    private static let settingsSize = NSSize(
        width: Layout.settingsWindowWidth.base,
        height: Layout.settingsContentHeight.base
    )

    /// Changes on files the sample tree lists: M, ?, A at the root and M in `Packages/CoreKit`.
    private static var treeStatus: GitRepositoryStatus {
        GitStatusFactory.status(
            changes: [
                GitStatusFactory.change("project.yml", worktree: .modified),
                GitStatusFactory.change("README.md", kind: .untracked),
                GitStatusFactory.change("Makefile", index: .added),
                GitStatusFactory.change("Packages/CoreKit/Package.swift", worktree: .modified),
            ],
            root: SnapshotProject.root
        )
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: Round3SnapshotTests.self).themes([.kiteSky, .highContrast])
    )
    func workspaceLettersAndClaudePills(theme: ThemeID) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let project = SnapshotProject(gitResult: .success(Self.treeStatus), sessions: SnapshotSessions.threeTabs())
            project.fixture.store.set(theme, for: AppSettings.appTheme)
            let workspace = try #require(await project.open())
            let palette = Palette(theme: theme)
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace).environment(\.palette, palette).tint(palette.accent),
                appearance: appearance
            )
            await SnapshotSessions.openTabs(3, in: workspace.terminal)
            await project.expandPackages(in: workspace, nested: true)
            _ = await Poll.until { workspace.git.treeStatusLetters != .none }
            let tabs = workspace.terminal.tabs
            // The selected first pill and the third run Claude; the second runs another job (the dot).
            workspace.terminal.claudeTabIDs = [tabs[0].id, tabs[2].id]
            let name = "fgR3-workspace-letters-claude-\(theme.rawValue)"
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            await project.close()
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func welcomeBranches() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let recents = ["Kite", "maple-web", "SwiftTerm", "kite-site", "api-gateway"].map {
            URL(filePath: "/Developer/\($0)", directoryHint: .isDirectory)
        }
        let oid = "1a2b3c4d5e6f708192a3b4c5d6e7f8091a2b3c4d"
        let service = FakePerFolderGitService(results: [
            recents[0]: .success(GitStatusFactory.status(head: .branch(name: "feature/project-rail-b", oid: oid))),
            recents[1]: .success(GitStatusFactory.status(head: .branch(name: "main", oid: oid))),
            recents[2]: .success(GitStatusFactory.status(head: .detached(oid: oid))),
            recents[3]: .success(GitStatusFactory.status(head: .unborn(name: "redesign"))),
        ])
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let fixture = WorkspaceFixture()
            fixture.store.set(recents, for: AppSettings.recentProjects)
            let branches = RecentBranchesViewModel(makeService: { service }, logger: WorkspaceFixture.logger)
            let picker = ProjectPickerViewModel(
                store: fixture.store, picker: FakeFolderPicker(),
                validator: FakeFolderValidator(directories: Set(recents)), appName: "Kite",
                logger: WorkspaceFixture.logger, restoresOpenProjects: false,
                version: AppVersion(version: "0.6", build: "27"), recentBranches: branches
            )
            await picker.refreshAvailability()
            let settings = AppearanceSettingsViewModel(store: fixture.store, appearanceApplier: FakeAppearanceApplier())
            let view = WelcomeView(viewModel: picker)
                .ignoresSafeArea()
                .frame(width: Self.welcomeSize.width, height: Self.welcomeSize.height)
                .windowChrome(.welcome, title: picker.windowTitle)
                .appTheme(settings)
            let window = SnapshotRenderer.window(with: view, appearance: appearance, size: Self.welcomeSize)
            _ = await Poll.until { branches.branches.count == 4 }
            try await SnapshotRenderer.render(
                window, name: "fgR3-welcome-branches", appearance: appearanceName, in: directory
            )
            window.close()
        }
    }

    /// The real panes with Search Everywhere's Settings navigation focusing the control (as
    /// `SettingsControlKeyboardTests`): the switch in General, the segmented control in Appearance.
    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func settingsFocusRings() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let focused: [(SettingsTab, SettingsControl)] = [
                (.general, .showHiddenFiles),
                (.appearance, .appearanceMode),
            ]
            for (tab, entry) in focused {
                let store = FakeSettingsStore()
                let settings = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
                let navigation = SettingsNavigationViewModel(selectedTab: tab)
                let view = SettingsView(
                    general: GeneralSettingsViewModel(store: store),
                    terminal: TerminalSettingsViewModel(appearance: settings, fontLister: FakeMonospacedFontLister()),
                    keymap: KeymapSettingsViewModel(store: store),
                    navigation: navigation
                )
                .appTheme(settings)
                .environment(TerminalEngineSettingsViewModel(store: store))
                let window = SnapshotRenderer.window(with: view, appearance: appearance, size: Self.settingsSize)
                navigation.show(entry)
                _ = await Poll.until { navigation.pendingFocus == nil }
                try await Task.sleep(for: SnapshotRenderer.settleTime)
                let name = "fgR3-focus-ring-\(tab.rawValue)"
                try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
                window.close()
            }
        }
    }
}

import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// The rail's view model over fakes: order, switching, ⌥⌘N, moves, status mapping, the poll, the context menu
/// actions and the footer.
@MainActor
struct ProjectRailViewModelTests {
    private static let kite = URL(filePath: "/projects/kite", directoryHint: .isDirectory)
    private static let web = URL(filePath: "/projects/maple-web", directoryHint: .isDirectory)
    private static let term = URL(filePath: "/projects/SwiftTerm", directoryHint: .isDirectory)

    private let source = FakeProjectRailSource([kite, web, term])
    private let switcher = FakeProjectWindowSwitcher()
    private let revealer = FakeFileRevealer()
    private let pasteboard = FakePasteboardWriter()
    private let opener = FakeProjectOpener()
    private let sleeper = FakeSleeper()
    private let settings = FakeSettingsStore()
    private let announcer = FakeProjectRailAnnouncer()

    private func makeViewModel() -> ProjectRailViewModel {
        let sleeper = sleeper
        return ProjectRailViewModel(
            source: source, switcher: switcher, revealer: revealer, pasteboard: pasteboard, opener: opener,
            settings: settings, announcer: announcer,
            logger: Logger(subsystem: "kite.tests", category: "ProjectRailViewModelTests"),
            sleep: { try await sleeper.sleep($0) }
        )
    }

    @Test func itemsFollowTheSourceOrder() {
        let viewModel = makeViewModel()
        #expect(viewModel.items.map(\.url) == [Self.kite, Self.web, Self.term])
        #expect(viewModel.items.map(\.initials) == ["KI", "MW", "ST"])
        #expect(viewModel.items.map(\.avatar) == [.violet, .violet, .teal])
        source.openProjectURLs = [Self.term, Self.kite]
        #expect(viewModel.items.map(\.url) == [Self.term, Self.kite])
    }

    @Test func clickingTheActiveTileDoesNothing() {
        let viewModel = makeViewModel()
        viewModel.switchTo(Self.kite, from: Self.kite)
        #expect(switcher.switches.isEmpty)
    }

    @Test func switchToBringsTheTargetForwardAtTheSourceFrame() {
        let viewModel = makeViewModel()
        viewModel.switchTo(Self.web, from: Self.kite)
        #expect(switcher.switches == [.init(target: Self.web, source: Self.kite)])
        viewModel.switchTo(URL(filePath: "/projects/closed", directoryHint: .isDirectory), from: Self.kite)
        #expect(switcher.switches.count == 1)
    }

    @Test func goToProjectBySlot() {
        let viewModel = makeViewModel()
        viewModel.goToProject(atShortcutIndex: 2, from: Self.kite)
        viewModel.goToProject(atShortcutIndex: 9, from: Self.kite)
        viewModel.goToProject(atShortcutIndex: 3, from: Self.web)
        viewModel.goToProject(atShortcutIndex: 4, from: Self.kite) // Out of range.
        viewModel.goToProject(atShortcutIndex: 0, from: Self.kite)
        viewModel.goToProject(atShortcutIndex: 10, from: Self.kite)
        viewModel.goToProject(atShortcutIndex: 1, from: Self.kite) // The current project.
        #expect(switcher.switches == [
            .init(target: Self.web, source: Self.kite),
            .init(target: Self.term, source: Self.kite),
            .init(target: Self.term, source: Self.web),
        ])
    }

    @Test func goToProjectEightAndNineWithTenProjects() {
        let urls = (1 ... 10).map { URL(filePath: "/projects/p\($0)", directoryHint: .isDirectory) }
        source.openProjectURLs = urls
        let viewModel = makeViewModel()
        viewModel.goToProject(atShortcutIndex: 8, from: urls[0])
        viewModel.goToProject(atShortcutIndex: 9, from: urls[0])
        #expect(switcher.switches.map(\.target) == [urls[7], urls[9]])
        #expect(viewModel.shortcutIndex(of: urls[7]) == 8)
        #expect(viewModel.shortcutIndex(of: urls[8]) == nil)
        #expect(viewModel.shortcutIndex(of: urls[9]) == 9)
    }

    @Test func moveUpAndDownReorderAndStopAtTheEnds() {
        let viewModel = makeViewModel()
        let groups = { source.openProjectURLs.map { [$0] } } // No worktrees: each project is its own group.
        let enabled = { (url: URL) in viewModel.moveItems(for: url, in: groups()).map(\.isEnabled) }
        #expect(enabled(Self.kite) == [false, true])
        #expect(enabled(Self.term) == [true, false])
        viewModel.move(Self.kite, by: 1, in: groups())
        #expect(source.openProjectURLs == [Self.web, Self.kite, Self.term])
        viewModel.move(Self.term, by: -1, in: groups())
        #expect(source.openProjectURLs == [Self.web, Self.term, Self.kite])
        viewModel.move(Self.web, by: -1, in: groups())
        viewModel.move(Self.kite, by: 1, in: groups())
        #expect(source.openProjectURLs == [Self.web, Self.term, Self.kite])
        #expect(viewModel.items.map(\.url) == [Self.web, Self.term, Self.kite])
    }

    @Test func dirtyAndBranchComeFromTheGitSnapshot() {
        source.snapshots[Self.kite] = ProjectRailSnapshot(branch: "main", changedFileCount: 12)
        source.snapshots[Self.web] = ProjectRailSnapshot(head: .detached(shortID: "1a2b3c4"), changedFileCount: 0)
        let items = makeViewModel().items
        #expect(items[0].head == .branch(name: "main"))
        #expect(items[0].changedFileCount == 12)
        #expect(items[0].isDirty)
        #expect(items[1].head == .detached(shortID: "1a2b3c4"))
        #expect(!items[1].isDirty)
        #expect(items[2].head == nil)
    }

    @Test func terminalAndClaudeComeFromThePoll() async {
        source.activities = [
            Self.kite: [.running(processNames: ["claude"])],
            Self.web: [.idle, .running(processNames: ["node"])],
            Self.term: [.idle],
        ]
        let viewModel = makeViewModel()
        #expect(viewModel.items.allSatisfy { !$0.isTerminalRunning && $0.claude == .none })
        viewModel.startPolling()
        #expect(await Poll.until { viewModel.poller?.roundCount == 1 })
        let items = viewModel.items
        #expect(items[0].isTerminalRunning && items[0].claude == .running)
        #expect(items[1].isTerminalRunning && items[1].claude == .none)
        #expect(!items[2].isTerminalRunning && items[2].claude == .none)
        source.activities[Self.term] = [.running(processNames: ["Claude"])]
        source.activities[Self.kite] = []
        #expect(await Poll.until { await sleeper.pendingCount == 1 })
        await sleeper.advance()
        #expect(await Poll.until { viewModel.poller?.roundCount == 2 })
        #expect(viewModel.items[0].claude == .none && !viewModel.items[0].isTerminalRunning)
        #expect(viewModel.items[2].claude == .running)
        #expect(await sleeper.durations.first == Timing.projectRailActivityPollInterval)
        viewModel.projectsDidChange() // Still open projects: keeps polling.
        #expect(viewModel.isPolling)
        source.openProjectURLs = []
        viewModel.projectsDidChange()
        #expect(!viewModel.isPolling)
    }

    @Test func pollEndsByItselfWhenNoProjectIsOpenAndRestarts() async {
        let viewModel = makeViewModel()
        viewModel.startPolling()
        #expect(await Poll.until { viewModel.poller?.roundCount == 1 })
        viewModel.startPolling() // Already running: no second loop.
        #expect(await Poll.until { await sleeper.pendingCount == 1 })
        #expect(viewModel.isPolling)
        source.openProjectURLs = []
        await sleeper.advance()
        #expect(await Poll.until { !viewModel.isPolling })
        #expect(viewModel.poller?.roundCount == 1)
        viewModel.startPolling() // Nothing open: does not start.
        #expect(!viewModel.isPolling)
        source.openProjectURLs = [Self.web]
        viewModel.startPolling()
        #expect(viewModel.isPolling)
        #expect(await Poll.until { viewModel.poller?.roundCount == 2 })
        viewModel.poller?.stop()
    }

    @Test func pollDoesNotStartWithoutAProject() {
        source.openProjectURLs = []
        let viewModel = makeViewModel()
        viewModel.startPolling()
        #expect(!viewModel.isPolling)
        #expect(source.probeCount == 0)
    }

    @Test func contextMenuActionsUseTheirServices() {
        let viewModel = makeViewModel()
        viewModel.closeProject(Self.web)
        viewModel.revealInFinder(Self.term)
        viewModel.copyPath(Self.kite)
        #expect(switcher.closeRequests == [Self.web])
        #expect(revealer.revealed == [Self.term])
        #expect(pasteboard.written == ["/projects/kite"])
    }

    @Test func recentsExcludeOpenProjects() {
        let closed = URL(filePath: "/projects/closed", directoryHint: .isDirectory)
        opener.recentItems = [
            RecentProjectItem(url: Self.web, isAvailable: true),
            RecentProjectItem(url: closed, isAvailable: true),
            RecentProjectItem(url: URL(filePath: "/projects/kite", directoryHint: .notDirectory), isAvailable: true),
        ]
        let viewModel = makeViewModel()
        #expect(viewModel.recentProjects.map(\.url) == [closed])
        #expect(viewModel.canClearRecents)
        viewModel.clearRecents()
        #expect(opener.clearCount == 1)
        #expect(viewModel.recentProjects.isEmpty)
    }

    @Test func openFolderAndRecentPresentTheProject() async {
        let viewModel = makeViewModel()
        let presenter = FakeProjectPresenter()
        await viewModel.openFolder(reportingTo: nil, presenter: presenter)
        #expect(opener.pickCount == 1)
        #expect(presenter.presented.isEmpty) // Cancelled.
        let picked = URL(filePath: "/projects/new", directoryHint: .isDirectory)
        opener.pickResult = Project(url: picked)
        await viewModel.openFolder(reportingTo: nil, presenter: presenter)
        let recent = RecentProjectItem(
            url: URL(filePath: "/projects/old", directoryHint: .isDirectory),
            isAvailable: true
        )
        await viewModel.openRecent(recent, reportingTo: nil, presenter: presenter)
        #expect(presenter.presented == [picked, recent.url])
        #expect(opener.openedRecents == [recent.url])
    }
}

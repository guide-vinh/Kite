import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// Tabs: exit status, restart, start errors, fallback notice, workspace teardown.
@MainActor
struct TerminalTabsLifecycleTests {
    private let fixture = TerminalTestFixture()

    @Test(arguments: [
        (TerminalExitStatus.exited(3), "3"),
        (TerminalExitStatus.signaled(9), "9"),
        (TerminalExitStatus.unknown, nil),
    ])
    func exitStatusIsShownInTheTab(status: TerminalExitStatus, number: String?) async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        let tab = try #require(viewModel.tabs.first)
        #expect(tab.exitStatus == nil)
        #expect(tab.exitMessage == nil)
        #expect(!tab.hasExited)
        #expect(tab.isRunning)

        try #require(fixture.session(of: tab)).simulateExit(status)
        #expect(tab.exitStatus == status)
        #expect(tab.hasExited)
        #expect(!tab.isRunning)
        let message = try #require(tab.exitMessage)
        #expect(message == TerminalExitText.message(for: status))
        #expect(!message.isEmpty)
        #expect(!message.hasPrefix("terminal.exit."))
        if let number {
            #expect(message.contains(number))
        }
        #expect(viewModel.tabs.count == 1)
    }

    @Test func exitTextsDifferPerKind() {
        let texts = [TerminalExitStatus.exited(1), .signaled(1), .unknown].map(TerminalExitText.message(for:))
        #expect(Set(texts).count == 3)
    }

    @Test func restartKeepsTabSlotAndStartsNewSession() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.newTab()
        viewModel.newTab()
        let tab = viewModel.tabs[1]
        let old = try #require(fixture.session(of: tab))
        old.simulateExit(.exited(0))

        viewModel.restart(id: tab.id)
        #expect(viewModel.tabs[1] === tab)
        #expect(viewModel.tabs[1].id == tab.id)
        let new = try #require(fixture.session(of: tab))
        #expect(new !== old)
        #expect(new.startCount == 1)
        #expect(old.startCount == 1)
        #expect(tab.exitStatus == nil)
        #expect(!tab.hasExited)
        #expect(tab.hostedView === new.view)
        #expect(fixture.sessionProvider.configurations.count == 4)
        #expect(fixture.sessionProvider.configurations[3] == fixture.sessionProvider.configurations[1])

        old.simulateExit(.signaled(15))
        #expect(tab.exitStatus == nil)
    }

    @Test func noUsableShellStartsNoSessionAndShowsError() async throws {
        let environment = ShellEnvironment(shell: nil, variables: [:], source: .fallback(.noUsableShell))
        let fixture = TerminalTestFixture(environment: environment)
        let viewModel = await fixture.makeActivatedViewModel()
        let tab = try #require(viewModel.tabs.first)
        #expect(fixture.sessionProvider.sessions.isEmpty)
        #expect(tab.session == nil)
        #expect(tab.error == .start(.noUsableShell))
        #expect(!tab.isRunning)
        let message = try #require(tab.errorMessage)
        #expect(!message.isEmpty)
        #expect(message == TerminalError.noUsableShell.errorDescription)

        viewModel.restart(id: tab.id)
        #expect(fixture.sessionProvider.sessions.isEmpty)
        #expect(tab.error == .start(.noUsableShell))
    }

    @Test func startFailureIsShownInThatTab() async {
        let projectRoot = fixture.projectRoot
        fixture.sessionProvider.queued = [
            FakeTerminalSession(),
            FakeTerminalSession(startError: .workingDirectoryMissing(projectRoot)),
        ]
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.newTab()
        let good = viewModel.tabs[0]
        let bad = viewModel.tabs[1]
        #expect(good.error == nil)
        #expect(bad.error == .start(.workingDirectoryMissing(projectRoot)))
        #expect(bad.session == nil)
        #expect(bad.hostedView == nil)
        #expect(bad.errorMessage?.contains("kite") == true)

        viewModel.restart(id: bad.id)
        #expect(bad.error == nil)
        #expect(bad.session != nil)
    }

    @Test func unsupportedViewIsATypedError() async throws {
        fixture.sessionProvider.queued = [FakeTerminalSession(view: NSObject())]
        let viewModel = await fixture.makeActivatedViewModel()
        let tab = try #require(viewModel.tabs.first)
        #expect(tab.error == .unsupportedView)
        #expect(fixture.sessionProvider.sessions.first?.startCount == 0)
        let message = try #require(tab.errorMessage)
        #expect(!message.isEmpty)
        #expect(message != "terminal.error.unsupportedView")
    }

    @Test func fallbackSourceShowsDismissibleNotice() async {
        let environment = ShellEnvironment(
            shell: TerminalTestFixture.shell,
            variables: [:],
            source: .fallback(.markerMissing)
        )
        let viewModel = await TerminalTestFixture(environment: environment).makeActivatedViewModel()
        #expect(viewModel.showsFallbackNotice)
        #expect(viewModel.tabs.count == 1)
        #expect(viewModel.tabs.first?.error == nil)
        viewModel.dismissFallbackNotice()
        #expect(!viewModel.showsFallbackNotice)
    }

    @Test func loginShellSourceShowsNoNotice() async {
        let viewModel = await fixture.makeActivatedViewModel()
        #expect(!viewModel.showsFallbackNotice)
    }

    @Test func teardownTerminatesEverySession() async {
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.newTab()
        viewModel.newTab()
        viewModel.terminateAll()
        #expect(fixture.sessionProvider.sessions.count == 3)
        #expect(fixture.sessionProvider.sessions.allSatisfy { $0.terminateCount == 1 })
        #expect(viewModel.tabs.isEmpty)
        #expect(!viewModel.canCreateTab)
        viewModel.newTab()
        #expect(viewModel.tabs.isEmpty)
    }

    /// Multi-window: opening a second project keeps the first one's terminals; closing a window ends only its own.
    @Test func closingOneProjectWindowEndsOnlyItsTerminals() async throws {
        await fixture.loader.load()
        let workspaceFixture = WorkspaceFixture()
        let projectA = Project(url: URL(filePath: "/projects/a", directoryHint: .isDirectory))
        let projectB = Project(url: URL(filePath: "/projects/b", directoryHint: .isDirectory))
        let registry = WorkspaceRegistry(
            store: fixture.settings,
            logger: Logger(subsystem: "kite.tests", category: "TerminalTabsLifecycleTests")
        ) {
            workspaceFixture.makeWorkspace(project: $0.url, loader: fixture.loader, terminal: fixture.makeViewModel())
        }
        let terminalA = registry.workspace(for: projectA).terminal
        await terminalA.activate()
        let sessionA = try #require(fixture.session(of: terminalA.tabs.first))

        let terminalB = registry.workspace(for: projectB).terminal
        await terminalB.activate()
        let sessionB = try #require(fixture.session(of: terminalB.tabs.first))
        #expect(terminalB !== terminalA)
        #expect(sessionA.terminateCount == 0)

        registry.close(projectA.url)
        #expect(sessionA.terminateCount == 1)
        #expect(terminalA.tabs.isEmpty)
        #expect(sessionB.terminateCount == 0)
        #expect(terminalB.tabs.count == 1)
    }
}

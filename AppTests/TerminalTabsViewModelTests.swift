import AppKit
import CoreKit
import Foundation
@testable import Kite
import Observation
import os
import Testing

/// Tabs: activation, open, switch, close, title, configuration.
@MainActor
struct TerminalTabsViewModelTests {
    private let fixture = TerminalTestFixture()

    @Test func loadingThenReadyOpensExactlyOneFirstTab() async {
        let fixture = TerminalTestFixture(suspendsUntilReleased: true)
        let viewModel = fixture.makeViewModel()
        let activation = Task { await viewModel.activate() }
        let loading = Task { await fixture.loader.load() }
        #expect(await waitUntil { await fixture.environmentProvider.resolveCount == 1 })
        #expect(viewModel.isLoading)
        #expect(viewModel.tabs.isEmpty)
        #expect(!viewModel.canCreateTab)
        viewModel.newTab()
        #expect(viewModel.tabs.isEmpty)

        await fixture.environmentProvider.release()
        await loading.value
        await activation.value
        #expect(!viewModel.isLoading)
        #expect(viewModel.tabs.count == 1)
        #expect(viewModel.selectedTabID == viewModel.tabs.first?.id)
        #expect(fixture.sessionProvider.sessions.count == 1)
        #expect(fixture.sessionProvider.sessions.first?.startCount == 1)

        await viewModel.activate()
        #expect(viewModel.tabs.count == 1)
        #expect(fixture.sessionProvider.sessions.count == 1)
    }

    @Test func newTabsAreAppendedAndSelected() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.newTab()
        viewModel.newTab()
        #expect(viewModel.tabs.count == 3)
        let last = try #require(viewModel.tabs.last)
        #expect(viewModel.selectedTabID == last.id)
        #expect(fixture.sessionProvider.sessions.map(\.startCount) == [1, 1, 1])
    }

    @Test func switchingTabsKeepsSessionsAndViews() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.newTab()
        let first = try #require(viewModel.tabs.first)
        let firstSession = try #require(first.session)
        let firstView = try #require(first.hostedView)
        #expect(firstView === firstSession.view)

        viewModel.select(id: first.id)
        #expect(viewModel.selectedTabID == first.id)
        try viewModel.select(id: #require(viewModel.tabs.last).id)
        viewModel.select(id: first.id)

        #expect(first.session === firstSession)
        #expect(first.hostedView === firstView)
        #expect(fixture.sessionProvider.sessions.count == 2)
        #expect(fixture.sessionProvider.sessions.allSatisfy { $0.startCount == 1 && $0.terminateCount == 0 })
    }

    @Test func selectingUnknownTabChangesNothing() async {
        let viewModel = await fixture.makeActivatedViewModel()
        let selected = viewModel.selectedTabID
        viewModel.select(id: UUID())
        #expect(viewModel.selectedTabID == selected)
    }

    @Test func closeTerminatesOnceAndSelectsNeighbour() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.newTab()
        viewModel.newTab()
        let ids = viewModel.tabs.map(\.id)
        let middle = try #require(fixture.session(of: viewModel.tabs[1]))
        viewModel.select(id: ids[1])

        viewModel.closeTab(id: ids[1])
        #expect(middle.terminateCount == 1)
        #expect(viewModel.tabs.map(\.id) == [ids[0], ids[2]])
        #expect(viewModel.selectedTabID == ids[2])

        viewModel.closeTab(id: ids[1])
        #expect(middle.terminateCount == 1)

        viewModel.closeTab(id: ids[2])
        #expect(viewModel.selectedTabID == ids[0])
    }

    @Test func closingUnselectedTabKeepsSelection() async {
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.newTab()
        let ids = viewModel.tabs.map(\.id)
        viewModel.closeTab(id: ids[0])
        #expect(viewModel.selectedTabID == ids[1])
    }

    @Test func closingLastTabLeavesNoTabsAndAllowsNewTab() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        let session = try #require(fixture.session(of: viewModel.tabs.first))
        viewModel.closeSelectedTab()
        #expect(viewModel.tabs.isEmpty)
        #expect(viewModel.selectedTabID == nil)
        #expect(session.terminateCount == 1)
        #expect(viewModel.canCreateTab)

        await viewModel.activate()
        #expect(viewModel.tabs.isEmpty)
        viewModel.newTab()
        #expect(viewModel.tabs.count == 1)
    }

    @Test func titleFollowsSessionTitle() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        let tab = try #require(viewModel.tabs.first)
        let session = try #require(fixture.session(of: tab))
        #expect(tab.title == "zsh")

        let changed = ChangeFlag()
        withObservationTracking {
            _ = tab.title
        } onChange: {
            changed.set()
        }
        session.title = "vim README.md"
        #expect(changed.isSet)
        #expect(tab.title == "vim README.md")
    }

    @Test func configurationUsesProjectRootAndFontFromSettings() async throws {
        fixture.settings.set("Menlo", for: AppSettings.terminalFontName)
        fixture.settings.set(15, for: AppSettings.terminalFontSize)
        _ = await fixture.makeActivatedViewModel()
        let configuration = try #require(fixture.sessionProvider.configurations.first)
        #expect(configuration.workingDirectory == fixture.projectRoot)
        #expect(configuration.fontName == "Menlo")
        #expect(configuration.fontSize == 15)
        #expect(configuration.shellEnvironment == TerminalTestFixture.loginEnvironment)
    }

    @Test func nilFontNameUsesSystemMonospacedFont() async throws {
        _ = await fixture.makeActivatedViewModel()
        let configuration = try #require(fixture.sessionProvider.configurations.first)
        let expectedSize = AppSettings.terminalFontSize.defaultValue
        let expectedName = NSFont.monospacedSystemFont(ofSize: CGFloat(expectedSize), weight: .regular).fontName
        #expect(configuration.fontSize == expectedSize)
        #expect(configuration.fontName == expectedName)
        // TerminalKit's resolver looks the font up by name; this name must resolve, so it logs no fallback warning.
        #expect(NSFont(name: configuration.fontName, size: CGFloat(expectedSize)) != nil)
    }

    @Test func focusTracking() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        let id = try #require(viewModel.selectedTabID)
        #expect(!viewModel.isTerminalFocused)
        viewModel.updateFocus(tabID: id, isFocused: true)
        #expect(viewModel.isTerminalFocused)
        viewModel.updateFocus(tabID: UUID(), isFocused: false)
        #expect(viewModel.isTerminalFocused)
        viewModel.updateFocus(tabID: id, isFocused: false)
        #expect(!viewModel.isTerminalFocused)
        viewModel.updateFocus(tabID: id, isFocused: true)
        viewModel.closeTab(id: id)
        #expect(!viewModel.isTerminalFocused)
    }
}

/// Thread-safe flag set from an observation `onChange` callback.
private final class ChangeFlag: Sendable {
    private let storage = OSAllocatedUnfairLock(initialState: false)

    var isSet: Bool {
        storage.withLock { $0 }
    }

    func set() {
        storage.withLock { $0 = true }
    }
}

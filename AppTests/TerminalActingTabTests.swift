import CoreKit
import Foundation
@testable import Kite
import Testing

/// TERMTAB: commands that act on "the current terminal" follow the terminal the user focused last
/// (`TerminalTabsViewModel.actingTab`), whether it is the editor area's active terminal or the panel's selected tab:
/// Resume AI Session…, Rename Terminal Tab… and ⌘T's current folder. Fakes only: no shell starts.
@MainActor
struct TerminalActingTabTests {
    private let fixture = TerminalTestFixture()
    private let packages = URL(filePath: "/projects/kite/Packages", directoryHint: .isDirectory)
    private let docs = URL(filePath: "/projects/kite/docs", directoryHint: .isDirectory)

    /// Two tabs: `top` moved to the editor area (its active tab) and focused, `panel` the panel's selected tab.
    private func split(
        placement: TerminalNewTabPlacement? = nil
    ) async throws -> (TerminalTabsViewModel, top: TerminalTab, panel: TerminalTab) {
        await fixture.loader.load()
        let viewModel = fixture.makeViewModel(newTabPlacement: placement)
        await viewModel.activate()
        let top = try #require(viewModel.tabs.first)
        viewModel.newTab()
        await viewModel.pendingNewTab?.value
        let panel = try #require(viewModel.tabs.last)
        viewModel.moveToEditorArea(id: top.id)
        viewModel.editorAreaActivated(top.id)
        viewModel.updateFocus(tabID: top.id, isFocused: true)
        return (viewModel, top, panel)
    }

    @Test func theActingTabIsTheTerminalFocusedLast() async throws {
        let (viewModel, top, panel) = try await split()
        defer { viewModel.terminateAll() }
        #expect(viewModel.selectedTabID == panel.id)
        #expect(viewModel.actingTab === top, "the top terminal had the keyboard last")

        viewModel.updateFocus(tabID: top.id, isFocused: false)
        #expect(viewModel.actingTab === top, "losing the keyboard to a non-terminal view keeps it acting")

        viewModel.updateFocus(tabID: panel.id, isFocused: true)
        #expect(viewModel.actingTab === panel)

        viewModel.updateFocus(tabID: top.id, isFocused: true)
        viewModel.editorAreaActivated(nil) // A file tab became the editor area's active tab.
        #expect(viewModel.actingTab === panel, "a hidden top terminal never acts")
    }

    @Test func withAnEmptyPanelTheTopTerminalActs() async throws {
        let (viewModel, top, panel) = try await split()
        defer { viewModel.terminateAll() }
        viewModel.closeTab(id: panel.id)
        viewModel.updateFocus(tabID: top.id, isFocused: false)
        #expect(viewModel.selectedTabID == nil)
        #expect(viewModel.actingTab === top)
    }

    @Test func resumeAISessionTypesInTheActingTab() async throws {
        let (viewModel, top, panel) = try await split()
        defer { viewModel.terminateAll() }
        #expect(viewModel.canResumeAISession)
        await viewModel.resumeAISession()
        #expect(fixture.session(of: top)?.typedLines.count == 1)
        #expect(fixture.session(of: panel)?.typedLines == [])

        viewModel.updateFocus(tabID: panel.id, isFocused: true)
        await viewModel.resumeAISession()
        #expect(fixture.session(of: panel)?.typedLines.count == 1)
        #expect(fixture.session(of: top)?.typedLines.count == 1)
    }

    @Test func resumeAISessionIsDisabledWhileAnAgentRunsInTheActingTab() async throws {
        let (viewModel, top, panel) = try await split()
        defer { viewModel.terminateAll() }
        viewModel.noteForegroundActivity([TerminalBusyTab(tabID: top.id, title: "", processNames: ["codex"])])
        #expect(!viewModel.canResumeAISession, "the top terminal acts, and an agent runs there")
        viewModel.updateFocus(tabID: panel.id, isFocused: true)
        #expect(viewModel.canResumeAISession)
    }

    @Test func renameTerminalTabRenamesTheActingTabEvenWithThePanelHidden() async throws {
        let (viewModel, top, panel) = try await split()
        defer { viewModel.terminateAll() }
        viewModel.setPanelShown(false)
        #expect(viewModel.canRenameSelectedTab, "the top terminal's chip is on screen")
        viewModel.beginRenameSelectedTab()
        #expect(viewModel.renamingTabID == top.id)
        viewModel.cancelRename(id: top.id)

        viewModel.updateFocus(tabID: panel.id, isFocused: true)
        #expect(!viewModel.canRenameSelectedTab, "a panel tab's pill is not on screen")
        viewModel.setPanelShown(true)
        viewModel.beginRenameSelectedTab()
        #expect(viewModel.renamingTabID == panel.id)
    }

    @Test func newTabOpensInTheActingTabsFolder() async throws {
        fixture.settings.set(TerminalNewTabFolder.currentTabFolder, for: AppSettings.terminalNewTabFolder)
        let placement = fixture.newTabPlacement(existingFolders: [packages, docs])
        let (viewModel, top, panel) = try await split(placement: placement)
        defer { viewModel.terminateAll() }
        fixture.session(of: top)?.shellWorkingDirectoryResult = packages
        fixture.session(of: panel)?.shellWorkingDirectoryResult = docs

        viewModel.newTab()
        await viewModel.pendingNewTab?.value
        #expect(fixture.sessionProvider.configurations.last?.workingDirectory == packages)

        viewModel.select(id: panel.id) // ⌘T selected its new tab; the user clicks the first panel tab again.
        viewModel.updateFocus(tabID: panel.id, isFocused: true)
        viewModel.newTab()
        await viewModel.pendingNewTab?.value
        #expect(fixture.sessionProvider.configurations.last?.workingDirectory == docs)
    }
}

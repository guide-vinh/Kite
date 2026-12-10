import CoreKit
import Foundation
@testable import Kite
import Testing

/// Rename Tab (FR-TERM-17) and the display title (FR-TERM-08) at the view model level, over fake sessions.
@MainActor
struct TerminalTabRenameTests {
    private let fixture = TerminalTestFixture()

    private func activated() async throws -> (TerminalTabsViewModel, TerminalTab, FakeTerminalSession) {
        let viewModel = await fixture.makeActivatedViewModel()
        let tab = try #require(viewModel.tabs.first)
        return try (viewModel, tab, #require(fixture.session(of: tab)))
    }

    @Test func displayTitleDropsTheTabsOwnShellPrefix() async throws {
        let (viewModel, tab, session) = try await activated()
        #expect(tab.shellName == "zsh") // From the environment's shell, `/bin/zsh`.
        #expect(tab.displayTitle == "zsh")
        session.title = "zsh — Packages"
        #expect(tab.displayTitle == "Packages")
        #expect(tab.title == "zsh — Packages") // The full title stays for the tooltip.
        session.title = "claude — Kite"
        #expect(tab.displayTitle == "claude — Kite")
        viewModel.terminateAll()
    }

    @Test func commitGivesTheTabACustomNameAndClosesTheField() async throws {
        let (viewModel, tab, _) = try await activated()
        viewModel.beginRename(id: tab.id)
        #expect(viewModel.renamingTabID == tab.id)
        #expect(!viewModel.canRenameSelectedTab) // The menu item while a field is open.
        viewModel.commitRename(id: tab.id, name: "  server  ")
        #expect(viewModel.renamingTabID == nil)
        #expect(tab.customName == "server")
        #expect(tab.displayTitle == "server")
        #expect(tab.nameForPrompts == "server")
        viewModel.terminateAll()
    }

    /// Rename Tab… on a pill that is not selected selects its tab, whose terminal is shown then: it must not take the
    /// keyboard from the rename field (run 48497137390 t05: "kitetabone" never reached the field).
    @Test func noTerminalTakesTheKeyboardWhileARenameFieldIsOpen() async throws {
        let (viewModel, first, _) = try await activated()
        viewModel.newTab()
        await viewModel.pendingNewTab?.value
        let second = try #require(viewModel.tabs.last)
        #expect(viewModel.selectedTabID == second.id)
        viewModel.beginRename(id: first.id)
        #expect(viewModel.selectedTabID == first.id)
        #expect(!viewModel.mayTakeFocus(tabID: first.id))
        #expect(!viewModel.mayTakeFocus(tabID: second.id))
        viewModel.commitRename(id: first.id, name: "kitetabone")
        #expect(viewModel.mayTakeFocus(tabID: first.id))
        viewModel.terminateAll()
    }

    @Test func cancelKeepsTheNameAndALateCommitIsIgnored() async throws {
        let (viewModel, tab, _) = try await activated()
        tab.rename(to: "server")
        viewModel.beginRename(id: tab.id)
        viewModel.cancelRename(id: tab.id)
        #expect(viewModel.renamingTabID == nil)
        // The field's focus loss after Escape must not commit the draft.
        viewModel.commitRename(id: tab.id, name: "draft")
        #expect(tab.customName == "server")
        viewModel.terminateAll()
    }

    @Test func anEmptyNameClearsTheCustomName() async throws {
        let (viewModel, tab, session) = try await activated()
        session.title = "zsh — Packages"
        tab.rename(to: "server")
        viewModel.beginRename(id: tab.id)
        viewModel.commitRename(id: tab.id, name: " \n ")
        #expect(tab.customName == nil)
        #expect(tab.displayTitle == "Packages")
        viewModel.terminateAll()
    }

    @Test func oscTitleChangesAreIgnoredWhileTheNameIsCustom() async throws {
        let (viewModel, tab, session) = try await activated()
        tab.rename(to: "server")
        session.title = "zsh — Elsewhere"
        session.title = "npm run dev"
        #expect(tab.displayTitle == "server")
        #expect(tab.title == "npm run dev") // Still followed for the tooltip and VoiceOver.
        #expect(TerminalTabAccessibilityTitle.text(for: tab).contains("npm run dev"))
        viewModel.terminateAll()
    }

    @Test func theCustomNameSurvivesARestart() async throws {
        let (viewModel, tab, session) = try await activated()
        tab.rename(to: "server")
        session.simulateExit(.exited(1))
        viewModel.restart(id: tab.id)
        #expect(fixture.session(of: tab) !== session)
        #expect(tab.isRunning)
        #expect(tab.customName == "server")
        #expect(tab.displayTitle == "server")
        viewModel.terminateAll()
    }

    @Test func renamingAnotherTabSelectsIt() async throws {
        let (viewModel, first, _) = try await activated()
        viewModel.newTab()
        #expect(viewModel.selectedTabID != first.id)
        viewModel.beginRename(id: first.id)
        #expect(viewModel.selectedTabID == first.id)
        #expect(viewModel.renamingTabID == first.id)
        viewModel.beginRename(id: UUID()) // Unknown tab: nothing changes.
        #expect(viewModel.renamingTabID == first.id)
        viewModel.terminateAll()
    }

    @Test func theMenuItemRenamesTheSelectedTabOnlyWhileThePanelIsShown() async throws {
        let (viewModel, tab, _) = try await activated()
        viewModel.isPanelShown = false
        #expect(!viewModel.canRenameSelectedTab)
        viewModel.beginRenameSelectedTab()
        #expect(viewModel.renamingTabID == nil)
        viewModel.isPanelShown = true
        #expect(viewModel.canRenameSelectedTab)
        viewModel.beginRenameSelectedTab()
        #expect(viewModel.renamingTabID == tab.id)
        viewModel.terminateAll()
    }

    @Test func voiceOverNamesTheCustomNameAndTheFullTitle() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let title = "zsh — Packages"
        #expect(TerminalTabAccessibilityTitle.text(customName: nil, sessionTitle: title, bundle: english) == title)
        #expect(
            TerminalTabAccessibilityTitle.text(
                customName: "server", sessionTitle: title, bundle: english, locale: Locale(identifier: "en")
            ) == "server, zsh — Packages"
        )
        #expect(
            TerminalTabAccessibilityTitle.text(
                customName: "máy chủ", sessionTitle: title, bundle: vietnamese, locale: Locale(identifier: "vi")
            ) == "máy chủ, zsh — Packages"
        )
    }
}

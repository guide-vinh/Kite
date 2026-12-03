import CoreKit
import Foundation
@testable import Kite
import Testing

/// TERMTAB: a terminal tab moves between the panel and the editor area keeping its session (same id, session, view,
/// one start, no terminate), the panel's selection stays one of its own tabs, the bell's "in view" follows the
/// editor area's active terminal, a move's focus claim, the acting tab and ⌘W's target, over fake sessions.
@MainActor
struct TerminalTabPlacementTests {
    private let fixture = TerminalTestFixture()

    /// An activated panel with `count` tabs (the first one `activate()` opens, then `count - 1` with ⌘T).
    private func panel(tabs count: Int) async -> TerminalTabsViewModel {
        let viewModel = await fixture.makeActivatedViewModel()
        for _ in 1 ..< count {
            viewModel.newTab()
        }
        return viewModel
    }

    @Test func movingUpAndBackKeepsTheSameSessionAndView() async throws {
        let viewModel = await panel(tabs: 2)
        let tab = try #require(viewModel.tabs.first)
        let session = try #require(tab.session)
        let view = try #require(tab.hostedView)
        var added: [(ids: [UUID], entry: EditorAreaTerminalEntry)] = []
        viewModel.onEditorAreaTabsAdded = { tabs, entry in added.append((tabs.map(\.id), entry)) }

        #expect(viewModel.moveToEditorArea(id: tab.id) === tab)
        #expect(tab.isInEditorArea)
        #expect(viewModel.editorAreaTabs.map(\.id) == [tab.id])
        #expect(viewModel.panelTabs.map(\.id) == [viewModel.tabs[1].id])
        #expect(viewModel.tabs.count == 2, "every terminal stays in `tabs`")
        #expect(added.isEmpty, "the workspace adds a moved tab itself")

        #expect(viewModel.moveToPanel(id: tab.id) === tab)
        #expect(!tab.isInEditorArea)
        #expect(tab.session === session)
        #expect(tab.hostedView === view)
        #expect(fixture.sessionProvider.sessions.map(\.startCount) == [1, 1])
        #expect(fixture.sessionProvider.sessions.allSatisfy { $0.terminateCount == 0 })
    }

    @Test func thePanelSelectsTheNeighbourAndTheMovedTabComesBackLastAndSelected() async {
        let viewModel = await panel(tabs: 3)
        let ids = viewModel.tabs.map(\.id)
        viewModel.select(id: ids[1])

        viewModel.moveToEditorArea(id: ids[1])
        #expect(viewModel.selectedTabID == ids[2], "the tab after the moved one, as a close does")
        #expect(viewModel.panelTabs.map(\.id) == [ids[0], ids[2]])

        viewModel.moveToPanel(id: ids[1])
        #expect(viewModel.panelTabs.map(\.id) == [ids[0], ids[2], ids[1]])
        #expect(viewModel.selectedTabID == ids[1])
    }

    @Test func movingTheLastPanelTabLeavesThePanelEmpty() async throws {
        let viewModel = await panel(tabs: 1)
        let tab = try #require(viewModel.tabs.first)
        viewModel.moveToEditorArea(id: tab.id)
        #expect(viewModel.panelTabs.isEmpty)
        #expect(viewModel.selectedTabID == nil)
        #expect(viewModel.selectedTab == nil)
        #expect(tab.isRunning)
    }

    @Test func movesOfUnknownOrWrongPlaceTabsChangeNothing() async throws {
        let viewModel = await panel(tabs: 1)
        let tab = try #require(viewModel.tabs.first)
        #expect(viewModel.moveToPanel(id: tab.id) == nil, "already in the panel")
        #expect(viewModel.moveToEditorArea(id: UUID()) == nil)
        viewModel.moveToEditorArea(id: tab.id)
        #expect(viewModel.moveToEditorArea(id: tab.id) == nil, "already in the editor area")
    }

    @Test func selectingAnEditorAreaTabRevealsItThereAndKeepsThePanelSelection() async throws {
        let viewModel = await panel(tabs: 2)
        let upper = try #require(viewModel.tabs.first)
        viewModel.moveToEditorArea(id: upper.id)
        let selected = viewModel.selectedTabID
        var revealed: [UUID] = []
        viewModel.onRevealEditorAreaTab = { revealed.append($0) }

        viewModel.select(id: upper.id)
        #expect(revealed == [upper.id])
        #expect(viewModel.selectedTabID == selected)
    }

    @Test func closingAnEditorAreaTabKeepsThePanelSelection() async throws {
        let viewModel = await panel(tabs: 3)
        let ids = viewModel.tabs.map(\.id)
        viewModel.moveToEditorArea(id: ids[0])
        viewModel.select(id: ids[2])
        viewModel.editorAreaActivated(ids[0])
        var closed: [UUID] = []
        viewModel.onTabClosed = { closed.append($0) }

        viewModel.closeTab(id: ids[0])
        #expect(closed == [ids[0]])
        #expect(viewModel.selectedTabID == ids[2])
        #expect(viewModel.editorAreaActiveTabID == nil)
        #expect(viewModel.tabs.map(\.id) == [ids[1], ids[2]])
    }

    @Test func closingTheSelectedPanelTabSelectsAPanelNeighbourNotAnEditorAreaTab() async {
        let viewModel = await panel(tabs: 3)
        let ids = viewModel.tabs.map(\.id)
        viewModel.moveToEditorArea(id: ids[2])
        viewModel.select(id: ids[1])
        viewModel.closeTab(id: ids[1])
        #expect(viewModel.selectedTabID == ids[0])
    }

    @Test func newTerminalInEditorAreaOpensThereAndLeavesThePanelAlone() async throws {
        let viewModel = await panel(tabs: 1)
        let selected = viewModel.selectedTabID
        var added: [(ids: [UUID], entry: EditorAreaTerminalEntry)] = []
        viewModel.onEditorAreaTabsAdded = { tabs, entry in added.append((tabs.map(\.id), entry)) }

        viewModel.newTabInEditorArea()
        let upper = try #require(viewModel.tabs.last)
        #expect(upper.isInEditorArea)
        #expect(upper.isRunning)
        #expect(viewModel.selectedTabID == selected)
        #expect(added.map(\.ids) == [[upper.id]])
        #expect(added.map(\.entry) == [.opened])
    }

    @Test func anEditorAreaTabIsInViewOnlyWhileActiveThereWhateverThePanelDoes() async throws {
        let viewModel = await panel(tabs: 2)
        let upper = try #require(viewModel.tabs.first)
        let lower = try #require(viewModel.tabs.last)
        viewModel.moveToEditorArea(id: upper.id)
        #expect(viewModel.bellVisibility(of: upper.id) == .stripVisible)

        viewModel.editorAreaActivated(upper.id)
        viewModel.setPanelShown(false)
        #expect(viewModel.bellVisibility(of: upper.id) == .inView)
        #expect(viewModel.bellVisibility(of: lower.id) == .hidden)
        #expect(viewModel.viewedTabIDs == [upper.id])

        viewModel.setPanelShown(true)
        #expect(viewModel.viewedTabIDs == [upper.id, lower.id], "both strips show a tab")

        viewModel.setWindowOnScreen(false)
        #expect(viewModel.bellVisibility(of: upper.id) == .hidden)
        #expect(viewModel.viewedTabIDs.isEmpty)
    }

    @Test func editorAreaActivationIgnoresPanelTabs() async throws {
        let viewModel = await panel(tabs: 1)
        let tab = try #require(viewModel.tabs.first)
        viewModel.editorAreaActivated(tab.id)
        #expect(viewModel.editorAreaActiveTabID == nil)
    }

    @Test func comingIntoViewInTheEditorAreaClearsTheBellMark() async throws {
        let viewModel = await panel(tabs: 2)
        let upper = try #require(viewModel.tabs.first)
        viewModel.moveToEditorArea(id: upper.id)
        upper.ringBell(visibility: viewModel.bellVisibility(of: upper.id), reduceMotion: true, now: .now)
        #expect(upper.bell.isMarked)
        viewModel.editorAreaActivated(upper.id)
        #expect(!upper.bell.isMarked)
    }

    @Test func aMoveClaimsTheKeyboardUntilATerminalTakesIt() async throws {
        let viewModel = await panel(tabs: 2)
        let moved = try #require(viewModel.tabs.first)
        let other = try #require(viewModel.tabs.last)
        viewModel.moveToEditorArea(id: moved.id)
        #expect(viewModel.mayTakeFocus(tabID: moved.id))
        #expect(!viewModel.mayTakeFocus(tabID: other.id), "the panel's new selection does not take it")

        viewModel.updateFocus(tabID: moved.id, isFocused: true)
        #expect(viewModel.mayTakeFocus(tabID: other.id))

        viewModel.moveToPanel(id: moved.id)
        #expect(!viewModel.mayTakeFocus(tabID: other.id))
        viewModel.select(id: other.id) // A click elsewhere ends the claim too.
        #expect(viewModel.mayTakeFocus(tabID: other.id))

        viewModel.mayTakeFocusOnShow = { false } // A card is open: nobody takes it.
        #expect(!viewModel.mayTakeFocus(tabID: moved.id))
    }

    @Test func theActingTabIsTheEditorAreaTerminalWhileItHadTheKeyboardLast() async throws {
        let viewModel = await panel(tabs: 2)
        let upper = try #require(viewModel.tabs.first)
        let lower = try #require(viewModel.tabs.last)
        viewModel.moveToEditorArea(id: upper.id)
        viewModel.editorAreaActivated(upper.id)
        #expect(viewModel.actingTabID == lower.id, "the panel's tab until the upper one is used")

        viewModel.updateFocus(tabID: upper.id, isFocused: true)
        viewModel.updateFocus(tabID: upper.id, isFocused: false) // Into its Chat pane: still the acting one.
        #expect(viewModel.actingTabID == upper.id)

        viewModel.updateFocus(tabID: lower.id, isFocused: true)
        #expect(viewModel.actingTabID == lower.id)

        viewModel.closeTab(id: lower.id)
        #expect(viewModel.actingTabID == upper.id, "no panel tab: the editor area's")
        viewModel.editorAreaActivated(nil)
        #expect(viewModel.actingTabID == nil)
    }

    @Test func commandWClosesTheFocusedEditorAreaTabNotThePanelSelection() async throws {
        let viewModel = await panel(tabs: 2)
        let upper = try #require(viewModel.tabs.first)
        let lower = try #require(viewModel.tabs.last)
        viewModel.moveToEditorArea(id: upper.id)
        viewModel.updateFocus(tabID: upper.id, isFocused: true)
        fixture.session(of: upper)?.foregroundActivityResult = .idle

        await viewModel.requestCloseSelectedTab()?.value
        #expect(viewModel.tabs.map(\.id) == [lower.id])
    }

    @Test func renamingAMovedTabEndsItsField() async throws {
        let viewModel = await panel(tabs: 2)
        let tab = try #require(viewModel.tabs.first)
        viewModel.beginRename(id: tab.id)
        viewModel.moveToEditorArea(id: tab.id)
        #expect(viewModel.renamingTabID == nil)
    }
}

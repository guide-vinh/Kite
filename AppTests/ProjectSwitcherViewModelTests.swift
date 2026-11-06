import Foundation
@testable import Kite
import Testing

/// `ProjectSwitcherViewModel` over a scripted source (project switcher spec §3, §4; brief 31 item 6).
@MainActor
struct ProjectSwitcherViewModelTests {
    private typealias Fixture = ProjectSwitcherFixture
    private let fixture = ProjectSwitcherFixture()

    private var viewModel: ProjectSwitcherViewModel {
        fixture.viewModel
    }

    @Test func initTouchesNoSource() {
        #expect(fixture.source.readCount == 0)
        #expect(fixture.source.checkCount == 0)
        #expect(viewModel.sections.isEmpty)
        #expect(viewModel.selectedRow == nil)
        #expect(fixture.source.readCount == 0, "nothing is read while the card was never asked for")
    }

    @Test func initialSelectionIsThePreviousProject() {
        viewModel.projectActivated(Fixture.term)
        viewModel.projectActivated(Fixture.kite)
        viewModel.present(fixture.context())
        #expect(fixture.names == ["SwiftTerm", "maple-web", "Kite", "kite-site", "old-api"])
        #expect(viewModel.selectedRow?.url == Fixture.term)
        #expect(viewModel.isPresented(in: Fixture.kite))
    }

    @Test func oneOpenProjectSelectsTheFirstRecent() {
        let fixture = ProjectSwitcherFixture(open: [Fixture.kite])
        fixture.viewModel.present(fixture.context())
        #expect(fixture.viewModel.selectedRow?.url == Fixture.site)
    }

    @Test func onlyTheCurrentProjectSelectsItAndReturnDismisses() {
        let fixture = ProjectSwitcherFixture(open: [Fixture.kite], recents: [])
        let viewModel = fixture.viewModel
        viewModel.present(fixture.context())
        #expect(viewModel.selectedRow?.kind == .current)
        #expect(viewModel.sections.map(\.kind) == [.open])
        viewModel.confirm()
        #expect(!viewModel.isPresented)
        #expect(fixture.windows.switches.isEmpty)
    }

    @Test func arrowsStopAtTheEnds() {
        viewModel.present(fixture.context())
        #expect(viewModel.selectedIndex == 0)
        viewModel.moveSelection(by: -1)
        #expect(viewModel.selectedIndex == 0, "no wrap at the top")
        for _ in 0 ..< 10 {
            viewModel.moveSelection(by: 1)
        }
        #expect(viewModel.selectedIndex == 4, "no wrap at the bottom")
        #expect(viewModel.selectedRow?.kind == .missing, "the selection can land on a missing row")
    }

    @Test func typingSelectsTheFirstRow() {
        viewModel.present(fixture.context())
        viewModel.moveSelection(by: 2)
        #expect(viewModel.selectedRow?.url == Fixture.kite)
        viewModel.query = "s"
        #expect(viewModel.selectedIndex == 0)
        #expect(viewModel.selectedRow?.id == viewModel.rows.first?.id)
        viewModel.query = "zzz"
        #expect(viewModel.selectedRow == nil)
        #expect(viewModel.rows.isEmpty)
        viewModel.confirm()
        #expect(viewModel.isPresented, "↩ with no row does nothing")
    }

    @Test func rowsChangingUnderTheSelectionKeepIt() {
        viewModel.present(fixture.context())
        viewModel.moveSelection(by: 3)
        #expect(viewModel.selectedRow?.url == Fixture.site)
        fixture.source.recents.insert(RecentProjectItem(url: Fixture.url("new"), isAvailable: true), at: 0)
        #expect(viewModel.selectedRow?.url == Fixture.site, "the row moved down, the selection went with it")
        #expect(viewModel.selectedIndex == 4)
    }

    @Test func aRowDisappearingClampsTheSelection() {
        viewModel.present(fixture.context())
        viewModel.moveSelection(by: 4)
        #expect(viewModel.selectedRow?.url == Fixture.gone)
        fixture.source.recents.removeAll { $0.url == Fixture.gone }
        #expect(viewModel.selectedRow?.url == Fixture.site)
        fixture.source.recents = []
        #expect(viewModel.selectedRow?.url == Fixture.kite)
    }

    @Test func aFolderCheckResultKeepsTheRowInPlace() {
        viewModel.present(fixture.context())
        viewModel.moveSelection(by: 3)
        fixture.source.recents[0] = RecentProjectItem(url: Fixture.site, isAvailable: false)
        #expect(viewModel.selectedRow?.url == Fixture.site)
        #expect(viewModel.selectedRow?.kind == .missing)
        #expect(
            fixture.names == ["maple-web", "SwiftTerm", "Kite", "kite-site", "old-api"],
            "no move, no section change"
        )
    }

    @Test func escDismissesAndOpensNothing() {
        var restored = 0
        viewModel.restoreFocus = { restored += 1 }
        viewModel.present(fixture.context())
        viewModel.dismiss()
        viewModel.dismiss()
        #expect(!viewModel.isPresented)
        #expect(restored == 1, "the keyboard goes back once")
        #expect(fixture.windows.switches.isEmpty)
        #expect(fixture.opener.openedRecents.isEmpty)
    }

    @Test func presentDoesNotWaitForTheFolderCheck() async {
        fixture.source.holdsCheck = true
        viewModel.present(fixture.context())
        #expect(viewModel.rows.count == 5, "the rows are there while the check is held")
        #expect(await Poll.until { fixture.source.checkCount == 1 })
        #expect(viewModel.rows.count == 5)
        fixture.source.releaseCheck()
        await viewModel.folderCheck?.value
    }

    @Test func thePresentingProjectClosingDismisses() {
        viewModel.present(fixture.context())
        viewModel.query = "web"
        viewModel.projectClosed(Fixture.kite)
        #expect(!viewModel.isPresented)
        #expect(!viewModel.isPresented(in: Fixture.kite), "a reopened window finds it closed")
    }

    @Test func anotherProjectClosingKeepsTheCardAndDropsOutOfTheOrder() {
        viewModel.projectActivated(Fixture.term)
        viewModel.projectActivated(Fixture.web)
        viewModel.present(fixture.context())
        viewModel.projectClosed(Fixture.web)
        fixture.source.open.removeAll { $0.url == Fixture.web }
        #expect(viewModel.isPresented(in: Fixture.kite))
        #expect(fixture.names.prefix(2) == ["SwiftTerm", "Kite"])
    }

    @Test func aSecondPresentInAnotherWindowMovesTheCard() {
        var restored = 0
        viewModel.restoreFocus = { restored += 1 }
        viewModel.present(fixture.context(Fixture.kite))
        viewModel.query = "web"
        viewModel.present(fixture.context(Fixture.web))
        #expect(!viewModel.isPresented(in: Fixture.kite))
        #expect(viewModel.isPresented(in: Fixture.web))
        #expect(restored == 1, "the first window gets its keyboard back")
        #expect(viewModel.query.isEmpty)
        #expect(viewModel.selectedRow?.kind != .current)
    }

    @Test func presentClosesTheWindowsOtherCardsFirst() {
        var isClosedFirst = false
        let viewModel = viewModel
        viewModel.present(fixture.context {
            isClosedFirst = !viewModel.isPresented
        })
        #expect(isClosedFirst)
    }

    @Test func returnOnAnOpenProjectDismissesThenSwitches() {
        viewModel.present(fixture.context())
        viewModel.confirm()
        #expect(!viewModel.isPresented)
        #expect(fixture.windows.switches == [.init(target: Fixture.web, source: Fixture.kite)])
    }

    @Test func returnOnTheCurrentProjectOnlyDismisses() throws {
        viewModel.present(fixture.context())
        try viewModel.confirm(#require(viewModel.rows.first { $0.kind == .current }))
        #expect(!viewModel.isPresented)
        #expect(fixture.windows.switches.isEmpty)
    }

    @Test func returnOnARecentGoesThroughTheRailsOpenPath() async throws {
        viewModel.present(fixture.context())
        try viewModel.confirm(#require(viewModel.rows.first { $0.kind == .recent }))
        #expect(!viewModel.isPresented)
        await viewModel.openTask?.value
        #expect(fixture.opener.openedRecents == [Fixture.site])
        #expect(fixture.presenter.presented == [Fixture.site])
    }

    @Test func footerFollowsTheSelection() {
        let navigate = PopupFooterHint.navigate.keys
        let enter = PopupFooterHint.open.keys
        let remove = PopupFooterHint.removeRecent.keys
        let close = PopupFooterHint.close.keys
        func keys(_ kind: ProjectSwitcherRow.Kind?, isQueryEmpty: Bool = true) -> [[Shortcut]] {
            let row = viewModelRow(kind)
            return PopupFooterHint.projectSwitcherFooter(for: row, isQueryEmpty: isQueryEmpty).map(\.keys)
        }
        viewModel.present(fixture.context())
        #expect(keys(.open) == [navigate, enter, close])
        #expect(keys(.current) == [navigate, close])
        #expect(keys(.recent) == [navigate, enter, remove, close])
        #expect(keys(.recent, isQueryEmpty: false) == [navigate, enter, close])
        #expect(keys(.missing) == [navigate, remove, close])
        #expect(keys(.missing, isQueryEmpty: false) == [navigate, close])
        #expect(keys(nil, isQueryEmpty: false) == [navigate, close])
    }

    private func viewModelRow(_ kind: ProjectSwitcherRow.Kind?) -> ProjectSwitcherRow? {
        viewModel.rows.first { $0.kind == kind }
    }
}

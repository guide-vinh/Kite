import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// The footer promises only what the keys do: every state of the popup, read from the real view model, and for each
/// the keys pressed against a fake that records what they really did.
@MainActor
struct BranchPopupKeysTests {
    private static let toggle = ShortcutRegistry.keymap(for: .jetBrains).shortcut(for: .branches)
    private static let toggleCap = "⌃⇧backtick"

    private static func branch(_ name: String, current: Bool = false) -> GitBranch {
        GitBranch(
            name: name, isCurrent: current, upstream: nil, lastCommitDate: Date(timeIntervalSince1970: 1000),
            subject: "subject", shortOID: "abc1234"
        )
    }

    private static let branches = [branch("main", current: true), branch("release/2.4"), branch("fix/gutter")]
    private static let others = [branch("release/2.4"), branch("fix/gutter")]

    private func opened(
        branches: [GitBranch] = branches,
        status: GitRepositoryStatus = GitStatusFactory.status()
    ) async -> BranchPopupFixture {
        let fixture = await BranchPopupFixture(branches: branches, status: status)
        await fixture.open()
        return fixture
    }

    private func caps(_ popup: BranchPopupViewModel) -> [String] {
        PopupFooterHint.branchFooter(keys: popup.keys, branches: Self.toggle).map { $0.keyCapText() }
    }

    /// The title beside ↩, or `nil` when ↩ is not offered.
    private func returnTitle(_ popup: BranchPopupViewModel) -> Text? {
        PopupFooterHint.branchFooter(keys: popup.keys, branches: Self.toggle)
            .first { $0.keyCapText() == "↩" }?.title
    }

    /// The commands the keys ran, without the list's own read.
    private func commands(_ fixture: BranchPopupFixture) -> [FakeBranchService.Call] {
        fixture.service.calls.filter { $0 != .branches }
    }

    /// Presses ↩ and ⌘↩ and expects that nothing ran and the popup stayed.
    private func expectKeysDoNothing(_ fixture: BranchPopupFixture) {
        fixture.popup.confirm()
        _ = fixture.popup.confirmAlternate()
        #expect(commands(fixture).isEmpty)
        #expect(fixture.popup.isPresented)
    }

    @Test func theListOffersSwitchAndNoCreateWithoutAName() async {
        let fixture = await opened()
        #expect(caps(fixture.popup) == ["↑↓", "↩", Self.toggleCap])
        #expect(returnTitle(fixture.popup) == PopupFooterHint.switchBranch.title)
        _ = fixture.popup.confirmAlternate()
        #expect(commands(fixture).isEmpty, "⌘↩ without a name")
        fixture.popup.confirm()
        await fixture.popup.waitUntilOperationEnds()
        #expect(commands(fixture) == [.switchBranch("release/2.4")])
    }

    @Test func aMatchingFilterOffersSwitchAndCreate() async {
        let fixture = await opened()
        fixture.popup.query = "gut"
        #expect(caps(fixture.popup) == ["↩", "⌘↩", Self.toggleCap].withNavigation)
        #expect(returnTitle(fixture.popup) == PopupFooterHint.switchBranch.title)
    }

    @Test func theCurrentBranchSelectedOffersClose() async {
        let fixture = await opened()
        fixture.popup.moveSelection(by: -1)
        #expect(fixture.popup.keys.returnAction == .close)
        #expect(caps(fixture.popup) == ["↑↓", "↩", Self.toggleCap])
        #expect(returnTitle(fixture.popup) == PopupFooterHint.closeBranchPopup.title)
        fixture.popup.confirm()
        #expect(!fixture.popup.isPresented)
        #expect(commands(fixture).isEmpty)
    }

    /// One action, one hint: the create row is the selection, so ↩ alone says it. ⌘↩ still works.
    @Test func aFilterWithNoMatchOffersCreateOnce() async {
        let fixture = await opened()
        fixture.popup.query = "brand-new"
        #expect(fixture.popup.content.rows.isEmpty)
        #expect(caps(fixture.popup) == ["↩", Self.toggleCap])
        #expect(returnTitle(fixture.popup) == PopupFooterHint.createSelectedBranch.title)
        _ = fixture.popup.confirmAlternate()
        await fixture.popup.waitUntilOperationEnds()
        #expect(commands(fixture) == [.createBranch("brand-new")])
    }

    @Test func returnOnTheOnlyCreateRowCreates() async {
        let fixture = await opened()
        fixture.popup.query = "brand-new"
        fixture.popup.confirm()
        await fixture.popup.waitUntilOperationEnds()
        #expect(commands(fixture) == [.createBranch("brand-new")])
    }

    @Test func theCreateRowSelectedOffersCreateOnce() async {
        let fixture = await opened()
        fixture.popup.query = "gut"
        fixture.popup.moveSelection(by: 1)
        #expect(fixture.popup.keys.returnAction == .create)
        #expect(fixture.popup.keys.commandReturnCreates)
        #expect(caps(fixture.popup) == ["↩", Self.toggleCap].withNavigation)
        #expect(returnTitle(fixture.popup) == PopupFooterHint.createSelectedBranch.title)
    }

    @Test func aDisabledCreateRowOffersNothing() async {
        let fixture = await opened()
        fixture.popup.query = "bad..name"
        #expect(fixture.popup.content.createRow?.isEnabled == false)
        #expect(caps(fixture.popup) == [Self.toggleCap])
        expectKeysDoNothing(fixture)
    }

    @Test func loadingOffersNothingUntilThereIsARow() async {
        let fixture = await BranchPopupFixture(branches: Self.branches, status: GitStatusFactory.status())
        fixture.service.hold(branches: true)
        fixture.popup.present()
        #expect(fixture.popup.loading == .loading(showsSkeleton: false))
        #expect(caps(fixture.popup) == [Self.toggleCap])
        expectKeysDoNothing(fixture)
        fixture.service.release()
        await fixture.popup.loadTask?.value
        #expect(caps(fixture.popup) == ["↑↓", "↩", Self.toggleCap])
    }

    @Test func anErrorOffersNothing() async {
        let fixture = await BranchPopupFixture(status: GitStatusFactory.status())
        fixture.service.setBranches(.failure(.commandFailed(exitCode: 128)))
        await fixture.open()
        #expect(caps(fixture.popup) == [Self.toggleCap])
        expectKeysDoNothing(fixture)
    }

    /// The create row is on screen under the error row, and it works: git stays the authority on the name.
    @Test func anErrorWithATypedNameOffersTheCreateRowItShows() async {
        let fixture = await BranchPopupFixture(status: GitStatusFactory.status())
        fixture.service.setBranches(.failure(.commandFailed(exitCode: 128)))
        await fixture.open()
        fixture.popup.query = "brand-new"
        #expect(caps(fixture.popup) == ["↩", Self.toggleCap])
        #expect(returnTitle(fixture.popup) == PopupFooterHint.createSelectedBranch.title)
    }

    @Test func anUnbornBranchOffersCloseAndNoSwitch() async {
        let fixture = await opened(status: GitStatusFactory.status(head: .unborn(name: "main")))
        #expect(fixture.popup.keys.returnAction == .close)
        #expect(caps(fixture.popup) == ["↩", Self.toggleCap])
        #expect(returnTitle(fixture.popup) == PopupFooterHint.closeBranchPopup.title)
        fixture.popup.query = "first"
        #expect(caps(fixture.popup) == ["↩", Self.toggleCap])
        #expect(returnTitle(fixture.popup) == PopupFooterHint.createSelectedBranch.title)
    }

    @Test func aDetachedHeadOffersSwitchAndCloseOnItsOwnRow() async {
        let status = GitStatusFactory.status(head: .detached(oid: "1a2b3c4d5e"))
        let fixture = await opened(branches: Self.others, status: status)
        #expect(fixture.popup.keys.returnAction == .switchBranch("release/2.4"))
        #expect(caps(fixture.popup) == ["↑↓", "↩", Self.toggleCap])
        fixture.popup.moveSelection(by: -1)
        #expect(fixture.popup.keys.returnAction == .close)
    }

    @Test(arguments: [GitOperation.merging, .rebasing])
    func aMergeOrRebaseOffersNoSwitchAndNoCreate(operation: GitOperation) async {
        let fixture = await opened(status: GitStatusFactory.status(operation: operation))
        #expect(caps(fixture.popup) == ["↑↓", Self.toggleCap])
        expectKeysDoNothing(fixture)
        fixture.popup.query = "brand-new"
        #expect(caps(fixture.popup) == [Self.toggleCap])
        expectKeysDoNothing(fixture)
    }

    /// ↩ on the current branch still closes during a merge, so that is what the footer says.
    @Test(arguments: [GitOperation.merging, .rebasing])
    func aMergeStillClosesOnTheCurrentBranch(operation: GitOperation) async {
        let fixture = await opened(status: GitStatusFactory.status(operation: operation))
        fixture.popup.moveSelection(by: -1)
        #expect(caps(fixture.popup) == ["↑↓", "↩", Self.toggleCap])
        #expect(returnTitle(fixture.popup) == PopupFooterHint.closeBranchPopup.title)
    }

    @Test func whileGitRunsOnlyTheToggleIsLeft() async {
        let fixture = await opened()
        fixture.service.hold(commands: true)
        fixture.popup.confirm()
        #expect(fixture.popup.flow.phase.isRunning)
        #expect(caps(fixture.popup) == [Self.toggleCap])
        fixture.service.release()
        await fixture.popup.waitUntilOperationEnds()
    }

    @Test func noToggleKeyLeavesNoHintForIt() {
        let keys = BranchPopupKeys(content: BranchPopupContent(), selectedIndex: 0, context: nil, phase: .list)
        #expect(PopupFooterHint.branchFooter(keys: keys, branches: nil).isEmpty)
    }
}

private extension [String] {
    /// The same key caps after ↑↓.
    var withNavigation: [String] {
        ["↑↓"] + self
    }
}

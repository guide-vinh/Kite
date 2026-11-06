import CoreKit
import Foundation
@testable import Kite
import Testing

/// The popup's list and keys with a fake service that records every call.
@MainActor
struct BranchPopupViewModelTests {
    private static func branch(_ name: String, current: Bool = false) -> GitBranch {
        GitBranch(
            name: name, isCurrent: current, upstream: nil, lastCommitDate: Date(timeIntervalSince1970: 1000),
            subject: "subject of \(name)", shortOID: "abc1234"
        )
    }

    private static let branches = [branch("main", current: true), branch("release/2.4"), branch("fix/gutter")]

    private func popup(
        branches: [GitBranch] = branches,
        status: GitRepositoryStatus = GitStatusFactory.status()
    ) async -> BranchPopupFixture {
        await BranchPopupFixture(branches: branches, status: status)
    }

    private func titles(_ popup: BranchPopupViewModel) -> [String] {
        popup.content.rows.map(\.title)
    }

    @Test func aPopupOpensOnTheListWithTheFirstOtherBranchSelected() async {
        let fixture = await popup()
        await fixture.open()
        #expect(fixture.popup.isPresented)
        #expect(titles(fixture.popup) == ["main", "release/2.4", "fix/gutter"])
        #expect(fixture.popup.selectedIndex == 1)
        #expect(fixture.service.calls == [.branches])
    }

    @Test func itDoesNotOpenOutsideARepository() async {
        let fixture = await BranchPopupFixture(result: .failure(.notARepository))
        #expect(!fixture.popup.isAvailable)
        fixture.popup.toggle()
        #expect(!fixture.popup.isPresented)
        #expect(fixture.service.calls.isEmpty)
    }

    @Test func toggleClosesAndReopeningReadsTheBranchesAgain() async {
        let fixture = await popup()
        await fixture.open()
        fixture.popup.toggle()
        #expect(!fixture.popup.isPresented)
        await fixture.open()
        #expect(fixture.service.calls == [.branches, .branches])
    }

    @Test func typingFiltersAndSelectsTheFirstMatch() async {
        let fixture = await popup()
        await fixture.open()
        fixture.popup.query = "GUT"
        #expect(titles(fixture.popup) == ["fix/gutter"])
        #expect(fixture.popup.content.rows.first?.highlights == [4 ..< 7])
        #expect(fixture.popup.selectedIndex == 0)
    }

    @Test func arrowsClampToTheRowsAndTheEnabledCreateRow() async {
        let fixture = await popup()
        await fixture.open()
        fixture.popup.query = "gut"
        #expect(fixture.popup.content.selectableCount == 2) // The row, then "Create branch “gut”".
        fixture.popup.moveSelection(by: 1)
        fixture.popup.moveSelection(by: 1)
        #expect(fixture.popup.selectedIndex == 1)
        fixture.popup.moveSelection(by: -5)
        #expect(fixture.popup.selectedIndex == 0)
    }

    @Test func returnSwitchesToTheSelectedBranch() async {
        let fixture = await popup()
        await fixture.open()
        fixture.popup.confirm()
        await fixture.popup.waitUntilOperationEnds()
        #expect(fixture.service.calls == [.branches, .switchBranch("release/2.4")])
        #expect(!fixture.popup.isPresented)
    }

    @Test func returnOnTheCurrentBranchJustCloses() async {
        let fixture = await popup()
        await fixture.open()
        fixture.popup.moveSelection(by: -1)
        fixture.popup.confirm()
        #expect(!fixture.popup.isPresented)
        #expect(fixture.service.calls == [.branches], "no process")
    }

    @Test func returnOnTheCreateRowCreatesAndSwitches() async {
        let fixture = await popup()
        await fixture.open()
        fixture.popup.query = "brand-new"
        #expect(fixture.popup.content.rows.isEmpty)
        fixture.popup.confirm()
        await fixture.popup.waitUntilOperationEnds()
        #expect(fixture.service.calls == [.branches, .createBranch("brand-new")])
    }

    @Test func commandReturnCreatesFromAnyRow() async {
        let fixture = await popup()
        await fixture.open()
        fixture.popup.query = "fi"
        #expect(fixture.popup.selectedIndex == 0)
        #expect(fixture.popup.confirmAlternate())
        await fixture.popup.waitUntilOperationEnds()
        #expect(fixture.service.calls == [.branches, .createBranch("fi")])
    }

    @Test func anInvalidNameKeepsItsCreateRowDisabledAndRunsNothing() async {
        let fixture = await popup()
        await fixture.open()
        fixture.popup.query = "my branch"
        let row = fixture.popup.content.createRow
        #expect(row?.problem == .invalid)
        #expect(row?.isEnabled == false)
        fixture.popup.confirm()
        #expect(fixture.popup.confirmAlternate())
        #expect(fixture.service.calls == [.branches])
        #expect(fixture.popup.isPresented)
    }

    @Test func anExistingNameIsNotCreated() async {
        let fixture = await popup()
        await fixture.open()
        fixture.popup.query = "main"
        #expect(fixture.popup.content.createRow?.problem == .exists(name: "main"))
    }

    @Test func aDirectoryOfRefsIsCheckedAgainstTheLoadedList() async {
        let fixture = await popup()
        await fixture.open()
        fixture.popup.query = "release"
        #expect(fixture.popup.content.createRow?.problem == .refDirectory(name: "release", ref: "release/2.4"))
    }

    @Test func theEmptyStateOffersReturnOnlyWhenReturnCreates() async {
        let fixture = await popup()
        await fixture.open()
        fixture.popup.query = "relase"
        #expect(fixture.popup.content.rows.isEmpty)
        #expect(fixture.popup.content.emptySource == "main")
        fixture.popup.query = "my new branch"
        #expect(fixture.popup.content.rows.isEmpty)
        #expect(fixture.popup.content.emptySource == nil, "an invalid name")
        let blocked = BranchPopupContent(
            branches: [], query: "relase",
            context: BranchPopupContext(head: .branch(name: "main"), operation: .merging),
            environment: BranchPopupContent.Environment(now: .now, calendar: .current)
        )
        #expect(blocked.emptySource == nil, "a merge blocks it")
    }

    @Test func aFailedLoadShowsItsErrorAndRetryReads() async {
        let fixture = await popup()
        fixture.service.setBranches(.failure(.commandFailed(exitCode: 128)))
        await fixture.open()
        guard case .failed = fixture.popup.loading else {
            Issue.record("expected failed, got \(fixture.popup.loading)")
            return
        }
        fixture.service.setBranches(.success(Self.branches))
        await fixture.popup.load()?.value
        #expect(fixture.popup.loading == .idle)
        #expect(titles(fixture.popup).count == 3)
    }

    @Test func theLoadingRowsWaitForTheDelay() async {
        let fixture = await popup()
        fixture.service.hold(branches: true)
        fixture.popup.present()
        #expect(fixture.popup.loading == .loading(showsSkeleton: false))
        #expect(await Poll.until { fixture.popup.loading == .loading(showsSkeleton: true) })
        fixture.service.release()
        #expect(await Poll.until { fixture.popup.loading == .idle })
    }

    @Test func aPopupClosedDuringTheLoadStaysClosed() async {
        let fixture = await popup()
        fixture.service.hold(branches: true)
        fixture.popup.present()
        let load = fixture.popup.loadTask
        fixture.popup.dismiss()
        fixture.service.release()
        await load?.value
        #expect(!fixture.popup.isPresented)
        #expect(fixture.popup.loading == .idle)
        #expect(fixture.popup.content.rows.isEmpty)
    }

    @Test func theListStopsAtTheLimitAndSaysHowManyMatch() async {
        let many = (0 ..< Limits.branchPopupRows + 12).map { Self.branch("b\($0)") }
        let fixture = await popup(branches: many)
        await fixture.open()
        #expect(fixture.popup.content.rows.count == Limits.branchPopupRows)
        #expect(fixture.popup.content.matchCount == many.count)
        #expect(fixture.popup.content.isLimited)
    }

    @Test func aDetachedHeadGetsTheCurrentRow() async {
        let status = GitStatusFactory.status(head: .detached(oid: "1a2b3c4d5e"))
        let fixture = await popup(branches: [Self.branch("main")], status: status)
        await fixture.open()
        let first = fixture.popup.content.rows.first
        #expect(first?.kind == .head)
        #expect(first?.isCurrent == true)
        #expect(first?.title.contains("1a2b3c4") == true)
        #expect(fixture.popup.selectedIndex == 1)
        fixture.popup.confirm()
        await fixture.popup.waitUntilOperationEnds()
        #expect(fixture.service.calls.last == .switchBranch("main"))
    }

    @Test func aBranchWithNoCommitsListsOnlyItselfAndCanCreate() async {
        let status = GitStatusFactory.status(head: .unborn(name: "main"))
        let fixture = await popup(branches: [Self.branch("other")], status: status)
        await fixture.open()
        #expect(fixture.service.calls.isEmpty, "nothing to list")
        #expect(fixture.popup.content.rows.map(\.kind) == [.head])
        fixture.popup.confirm()
        #expect(!fixture.popup.isPresented, "the only row is current: ↩ closes")
        await fixture.open()
        fixture.popup.query = "first"
        #expect(fixture.popup.content.createRow?.isEnabled == true)
        fixture.popup.query = "main"
        #expect(fixture.popup.content.createRow?.problem == .exists(name: "main"))
    }

    @Test(arguments: [GitOperation.merging, .rebasing])
    func aMergeOrRebaseBlocksSwitchingAndCreating(operation: GitOperation) async throws {
        let fixture = await popup(status: GitStatusFactory.status(operation: operation))
        await fixture.open()
        #expect(fixture.popup.isPresented)
        let english = try LocalizationBundle.bundle(for: "en")
        let reason = fixture.popup.context?.blockedReason(bundle: english)
        #expect(reason == (operation == .merging
                ? "Finish or abort the merge first." : "Finish or abort the rebase first."))
        fixture.popup.confirm()
        #expect(fixture.popup.flow.phase == .list)
        fixture.popup.query = "fresh"
        #expect(fixture.popup.content.createRow?.isEnabled == false)
        fixture.popup.confirm()
        #expect(fixture.popup.confirmAlternate())
        #expect(fixture.service.calls == [.branches])
    }
}

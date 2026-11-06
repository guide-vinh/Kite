import CoreKit
import Foundation
@testable import Kite
import Testing

/// The switch flow through the view model, with a fake that records every call: nothing destructive-adjacent runs
/// before the user confirms, and cancelling leaves the service untouched.
@MainActor
struct BranchPopupSwitchTests {
    private static let branches = [
        GitBranch(
            name: "main", isCurrent: true, upstream: nil, lastCommitDate: .distantPast, subject: "s",
            shortOID: "abc1234"
        ),
        GitBranch(
            name: "other", isCurrent: false, upstream: nil, lastCommitDate: .distantPast, subject: "s",
            shortOID: "def5678"
        ),
    ]
    private let other = BranchSwitchTarget(name: "other", action: .existing)
    private let files = ["a.txt"]

    private func opened() async -> BranchPopupFixture {
        let status = GitStatusFactory.status(changes: [
            GitStatusFactory.change("a.txt", worktree: .modified), GitStatusFactory.change(
                "b.txt",
                worktree: .modified
            ),
        ])
        let fixture = await BranchPopupFixture(branches: Self.branches, status: status)
        await fixture.open()
        return fixture
    }

    /// Selected "other", refused by git.
    private func refused() async -> BranchPopupFixture {
        let fixture = await opened()
        fixture.service.setSwitchFailure(.wouldOverwrite(files: files))
        fixture.popup.confirm()
        await fixture.popup.waitUntilOperationEnds()
        return fixture
    }

    @Test func aQuickSwitchShowsNoCardAndCloses() async {
        let fixture = await opened()
        fixture.popup.confirm()
        await fixture.popup.waitUntilOperationEnds()
        #expect(!fixture.popup.isPresented)
        #expect(fixture.popup.flow.phase == .list)
    }

    @Test func theStatusIsReadAgainAfterASwitch() async {
        let fixture = await opened()
        let before = await fixture.status.callCount
        fixture.popup.confirm()
        await fixture.popup.waitUntilOperationEnds()
        await fixture.git.waitUntilIdle()
        #expect(await fixture.status.callCount > before)
    }

    @Test func theStatusIsReadAgainAfterAFailure() async {
        let fixture = await opened()
        let before = await fixture.status.callCount
        fixture.service.setSwitchFailure(.switchFailed(output: "hook said no"))
        fixture.popup.confirm()
        await fixture.popup.waitUntilOperationEnds()
        await fixture.git.waitUntilIdle()
        #expect(await fixture.status.callCount > before, "a failing hook may have moved HEAD")
    }

    @Test func aSlowSwitchShowsTheProgressCardAndEscCancelsIt() async {
        let fixture = await opened()
        fixture.service.hold(commands: true)
        fixture.popup.confirm()
        #expect(fixture.popup.flow.phase == .switching(other, showsProgress: false))
        #expect(await Poll.until { fixture.popup.flow.phase == .switching(other, showsProgress: true) })
        fixture.popup.dismiss()
        #expect(!fixture.popup.isPresented)
        await fixture.popup.waitUntilOperationEnds()
        #expect(fixture.service.wasCancelled)
    }

    @Test func aClickOutsideDoesNotStopARunningSwitch() async {
        let fixture = await opened()
        fixture.service.hold(commands: true)
        fixture.popup.confirm()
        fixture.popup.scrimClicked()
        #expect(fixture.popup.isPresented)
        #expect(!fixture.service.wasCancelled)
        fixture.service.release()
        await fixture.popup.waitUntilOperationEnds()
        #expect(!fixture.popup.isPresented)
    }

    @Test func aCancelledSwitchCannotTouchTheNextOpening() async {
        let fixture = await opened()
        fixture.service.hold(commands: true)
        fixture.popup.confirm()
        let stopped = fixture.popup.operationTask
        fixture.popup.dismiss()
        await fixture.open()
        fixture.service.setSwitchFailure(.commandFailed(exitCode: 1))
        await stopped?.value
        #expect(fixture.popup.isPresented)
        #expect(fixture.popup.flow.phase == .list)
    }

    @Test func aRefusalShowsTheFilesWithTheirLetters() async {
        let fixture = await refused()
        #expect(fixture.popup.flow.phase == .refused(other, files: files))
        #expect(fixture.popup.conflictRows(files).map(\.status) == [.modified])
        #expect(fixture.popup.isPresented)
    }

    @Test func refusedThenCancelRunsNoStash() async {
        let fixture = await refused()
        let calls = fixture.service.calls
        fixture.popup.dismiss()
        #expect(!fixture.popup.isPresented)
        #expect(fixture.service.calls == calls)
    }

    @Test func askingToStashRunsNothingUntilTheConfirmation() async {
        let fixture = await refused()
        let calls = fixture.service.calls
        fixture.popup.requestStash()
        #expect(fixture.popup.flow.phase == .confirmStash(other, files: files))
        #expect(fixture.service.calls == calls, "the confirmation card is up: no call yet")
        fixture.popup.confirm()
        await fixture.popup.waitUntilOperationEnds()
        #expect(fixture.service.calls == calls + [.stashAndSwitch("other")])
        #expect(!fixture.popup.isPresented)
    }

    @Test func returnOnTheRefusedCardDoesNotStash() async {
        let fixture = await refused()
        let calls = fixture.service.calls
        fixture.popup.confirm()
        #expect(fixture.popup.flow.phase == .refused(other, files: files))
        #expect(fixture.service.calls == calls)
    }

    @Test func escOnTheConfirmationGoesBackAndRunsNothing() async {
        let fixture = await refused()
        let calls = fixture.service.calls
        fixture.popup.requestStash()
        fixture.popup.dismiss()
        #expect(fixture.popup.flow.phase == .refused(other, files: files))
        #expect(fixture.popup.isPresented)
        #expect(fixture.service.calls == calls)
    }

    @Test func aClickOutsideTheConfirmationGoesBackAndRunsNothing() async {
        let fixture = await refused()
        let calls = fixture.service.calls
        fixture.popup.requestStash()
        fixture.popup.scrimClicked()
        #expect(fixture.popup.flow.phase == .refused(other, files: files))
        #expect(fixture.service.calls == calls)
    }

    @Test func escCannotStopARunningStash() async {
        let fixture = await refused()
        fixture.popup.requestStash()
        fixture.service.hold(commands: true)
        fixture.popup.confirm()
        fixture.popup.dismiss()
        #expect(fixture.popup.isPresented)
        #expect(!fixture.service.wasCancelled)
        fixture.service.release()
        await fixture.popup.waitUntilOperationEnds()
        #expect(!fixture.popup.isPresented)
    }

    @Test func aFailedSwitchAfterTheStashSaysItIsKeptAndRetryDoesNotStashAgain() async {
        let fixture = await refused()
        fixture.service.setStashFailure(.switchFailedAfterStash)
        fixture.popup.requestStash()
        fixture.popup.confirm()
        await fixture.popup.waitUntilOperationEnds()
        #expect(fixture.popup.flow.phase == .stashKept(other))
        fixture.service.setSwitchFailure(nil)
        fixture.popup.retry()
        await fixture.popup.waitUntilOperationEnds()
        #expect(fixture.service.calls.filter { $0 == .stashAndSwitch("other") }.count == 1)
        #expect(fixture.service.calls.last == .switchBranch("other"))
        #expect(!fixture.popup.isPresented)
    }

    @Test func aFailureShowsGitsOutputAndRetryRunsAgain() async {
        let fixture = await opened()
        fixture.service.setSwitchFailure(.switchFailed(output: "fatal: Unable to create index.lock"))
        fixture.popup.confirm()
        await fixture.popup.waitUntilOperationEnds()
        guard case let .failed(_, _, output) = fixture.popup.flow.phase else {
            Issue.record("expected failed, got \(fixture.popup.flow.phase)")
            return
        }
        #expect(output == "fatal: Unable to create index.lock")
        fixture.service.setSwitchFailure(nil)
        fixture.popup.retry()
        await fixture.popup.waitUntilOperationEnds()
        #expect(!fixture.popup.isPresented)
    }

    @Test func theQueryIsIgnoredWhileACardReplacesTheList() async {
        let fixture = await refused()
        fixture.popup.query = "typed"
        #expect(fixture.popup.query.isEmpty)
    }

    @Test func theCardsSayWhatSpecSays() throws {
        let en = try LocalizationBundle.bundle(for: "en")
        let vi = try LocalizationBundle.bundle(for: "vi")
        typealias Text = BranchPopupText
        #expect(Text.stashTitle(1, name: "main", bundle: en) == "Stash 1 change and switch to main?")
        #expect(Text.stashTitle(2, name: "main", bundle: en) == "Stash 2 changes and switch to main?")
        #expect(Text.stashTitle(2, name: "main", bundle: vi) == "Stash 2 thay đổi rồi chuyển sang main?")
        #expect(Text.progressMessage(1, bundle: en) == "Carrying 1 uncommitted change. Terminals keep running.")
        #expect(Text.progressMessage(5, bundle: en) == "Carrying 5 uncommitted changes. Terminals keep running.")
        #expect(Text.progressMessage(0, bundle: en) == "Terminals keep running.")
        #expect(Text.refusedMessage(1, bundle: en) == "Your local changes to 1 file would be overwritten by checkout.")
        #expect(Text.refusedMessage(2, bundle: vi) == "Thay đổi cục bộ ở 2 tệp sẽ bị ghi đè khi checkout.")
        #expect(Text.stashKept(bundle: en) == "Your changes are stashed as stash@{0}.")
        #expect(Text.limit(412, bundle: en) == "Type to filter 412 branches")
        #expect(Text.stashMessage("main", bundle: en).contains("“kite: switch to main”"))
    }
}

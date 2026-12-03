import AppKit
import CoreKit
@testable import Kite
import Testing

/// G5, Remove Worktree…'s alerts in a real project window (`WorktreeSheetHost`, fakes only), answered with their own
/// buttons as a user does (`AlertSheetProbe`): Cancel is the default button (Return) on every dialog, "Remove
/// Anyway…" leads to the second alert, which names the lost files and whose destructive button is not the default,
/// and only that button removes (consent `.discardingChanges` for changed files, `.keepingUnmergedCommits` for
/// unmerged commits on a clean tree).
@MainActor
@Suite(.serialized)
struct WorktreeRemovalHostedTests {
    private static let dirty = WorktreeFixtures.check(changed: ["Sources/a.swift"], unmerged: 1)

    private func begin(_ host: WorktreeSheetHost, check: GitWorktreeRemovalCheck) async {
        await host.service.script(check: .success(check))
        await host.actions.removal.begin(
            WorktreeFixtures.linked, mainWorktree: WorktreeSheetHost.harbor, origin: WorktreeSheetHost.harbor,
            errors: nil
        )
    }

    /// The buttons of the alert once it is fully built. The sheet is attached before the SwiftUI alert bridge has
    /// given its buttons their key equivalents; under load a check right after the attach saw no default button. Every
    /// dialog here has one default button (Return), so waiting for it settles the alert without deciding which it is.
    private func buttons(of host: WorktreeSheetHost) async -> [NSButton] {
        func current() -> [NSButton] {
            FirstClickProbe.views(of: NSButton.self, under: host.window.attachedSheet?.contentView)
        }
        _ = await Poll.until { current().contains { isDefault($0) } }
        return current()
    }

    private func isDefault(_ button: NSButton?) -> Bool {
        button?.keyEquivalent == "\r"
    }

    @Test func removeAnywayLeadsToTheSecondAlertAndOnlyItsButtonRemoves() async throws {
        let host = try await WorktreeSheetHost.make()
        let probe = AlertSheetProbe(window: host.window)
        await begin(host, check: Self.dirty)
        let first = await buttons(of: host)
        let cancel = WorktreeRemovalText.cancel()
        #expect(isDefault(first.first { $0.title == cancel }), "Cancel is the default of the refusal")
        try await probe.press(WorktreeRemovalText.removeAnyway())
        let second = await buttons(of: host)
        let delete = WorktreeRemovalText.destructiveButton(.confirmLoss(Self.dirty))
        #expect(second.map(\.title).contains(delete), "the second alert: \(second.map(\.title))")
        #expect(isDefault(second.first { $0.title == cancel }), "Cancel is the default of the second alert")
        #expect(!isDefault(second.first { $0.title == delete }))
        #expect(await host.service.removals.isEmpty, "nothing removed before the second answer")
        try await probe.press(delete)
        #expect(await Poll.until { await host.service.removals.count == 1 })
        #expect(await host.service.removals.map(\.consent) == [.discardingChanges])
        #expect(probe.endsFromRender == 0)
        await host.close()
    }

    @Test func unmergedCommitsOnACleanTreeAreRemovedKeepingTheCommits() async throws {
        let host = try await WorktreeSheetHost.make()
        let probe = AlertSheetProbe(window: host.window)
        let unmerged = WorktreeFixtures.check(unmerged: 2)
        await begin(host, check: unmerged)
        _ = await buttons(of: host)
        try await probe.press(WorktreeRemovalText.removeAnyway())
        let remove = WorktreeRemovalText.destructiveButton(.confirmLoss(unmerged))
        #expect(await buttons(of: host).map(\.title).contains(remove))
        try await probe.press(remove)
        #expect(await Poll.until { await host.service.removals.count == 1 })
        #expect(await host.service.removals.map(\.consent) == [.keepingUnmergedCommits], "no --force for commits")
        await host.close()
    }

    @Test func cancelOnTheCleanConfirmationRemovesNothing() async throws {
        let host = try await WorktreeSheetHost.make()
        let probe = AlertSheetProbe(window: host.window)
        await begin(host, check: WorktreeFixtures.check())
        let buttons = await buttons(of: host)
        #expect(isDefault(buttons.first { $0.title == WorktreeRemovalText.cancel() }))
        try await probe.press(WorktreeRemovalText.cancel())
        #expect(host.actions.removal.prompt == nil)
        #expect(await host.service.removals.isEmpty)
        #expect(await Poll.until { host.window.firstResponder === host.terminal }, "the keyboard is back")
        await host.close()
    }
}

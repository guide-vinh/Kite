import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// G5: ⌃⇧⌘T New AI Session in New Worktree…, the same key in both presets without a conflict, one menu item right
/// after New AI Session, disabled without a project window; Git → Remove Worktree… disabled there too; and the reasons
/// each item is disabled with (no project, reading, not a repository, a submodule, no tab, main, not a worktree).
@MainActor
struct WorktreeCommandTests {
    private static let key = Shortcut(key: "t", modifiers: [.control, .shift, .command])

    @Test(arguments: KeymapPreset.allCases)
    func controlShiftCommandTInBothPresets(preset: KeymapPreset) {
        let keymap = ShortcutRegistry.keymap(for: preset)
        #expect(keymap.shortcut(for: .newAISessionInWorktree) == Self.key)
        #expect(ShortcutRegistry.context(of: .newAISessionInWorktree) == .global)
        #expect(keymap.bindings.filter { $0.shortcut == Self.key }.map(\.action) == [.newAISessionInWorktree])
        #expect(keymap.conflicts().isEmpty)
        #expect(!ShortcutRegistry.reservedSystemShortcuts.contains(Self.key))
    }

    @Test func titlesAreLocalized() throws {
        #expect(try ShortcutAction.newAISessionInWorktree.title(bundle: LocalizationBundle.bundle(for: "en"))
            == "New AI Session in New Worktree")
        #expect(try ShortcutAction.newAISessionInWorktree.title(bundle: LocalizationBundle.bundle(for: "vi"))
            == "Phiên AI mới trong worktree mới")
    }

    @Test func oneMenuItemRightAfterNewAISessionDisabledWithoutAProject() async throws {
        let items = try await MainMenuProbe.items(for: Self.key)
        #expect(items.count == 1, "\(items.map(\.title))")
        let item = try #require(items.first)
        #expect(item.title == String(localized: "terminal.menu.newAISessionInWorktree", table: "Terminal"))
        let newSession = try #require(try await MainMenuProbe.items(key: "t", modifiers: [.command, .shift]).first)
        let menu = try #require(item.menu)
        #expect(menu === newSession.menu)
        #expect(menu.index(of: item) == menu.index(of: newSession) + 1)
        #expect(try !(MainMenuProbe.upToDateItem(for: Self.key)).isEnabled)
    }

    // MARK: Reasons

    private func actions(facts: ProjectWorktreeFacts) -> WorktreeActions {
        let logger = Logger(subsystem: "kite.tests", category: "WorktreeCommandTests")
        let service = FakeWorktreeService(context: .success(WorktreeFixtures.context()))
        let launcher = WorktreeSessionLauncher(.init(
            service: { service }, opener: FakeProjectFolderOpener(), placeFromSystem: { _ in },
            startSession: { _ in true }, showNotice: { _, _ in }, worktreesChanged: { _ in }, logger: logger
        ))
        let removal = WorktreeRemovalViewModel(.init(
            service: { service }, closeProject: { _ in .closed }, report: { _, _ in }, forgetRecent: { _ in },
            worktreesChanged: { _, _ in }, logger: logger
        ))
        return WorktreeActions(facts: facts, launcher: launcher, removal: removal) { _ in nil }
    }

    @Test func theReasonsFollowTheFacts() async {
        let workspace = WorkspaceFixture()
        let fixture = workspace.makeWorkspace(project: WorktreeFixtures.main)
        let service = FakeWorktreeService(context: .failure(.notARepository))
        let facts = ProjectWorktreeFacts(service: { service }, logger: WorkspaceFixture.logger)
        let actions = actions(facts: facts)
        #expect(actions.newSessionUnavailableReason(nil) == .noProject)
        #expect(actions.removalUnavailableReason(nil) == .noProject)
        #expect(actions.newSessionUnavailableReason(fixture) == .reading)
        await facts.refresh(WorktreeFixtures.main)
        #expect(actions.newSessionUnavailableReason(fixture) == .notRepository)
        #expect(actions.removalUnavailableReason(WorktreeFixtures.main) == .notWorktree)
        await service.script(context: .success(WorktreeFixtures.context(isSubmodule: true)))
        await facts.refresh(WorktreeFixtures.main)
        #expect(actions.newSessionUnavailableReason(fixture) == .submodule)
        await service.script(context: .success(WorktreeFixtures.context(linked: true)))
        await facts.refresh(WorktreeFixtures.main)
        #expect(actions.newSessionUnavailableReason(fixture) == .cannotOpenTab, "the shell is not ready")
        #expect(actions.removalUnavailableReason(WorktreeFixtures.main) == .mainWorktree)
        await facts.refresh(WorktreeFixtures.linked)
        #expect(facts.fact(for: WorktreeFixtures.linked)?.isLinked == true)
        #expect(facts.fact(for: WorktreeFixtures.linked)?.mainWorktree == WorktreeFixtures.main)
        #expect(actions.removalUnavailableReason(WorktreeFixtures.linked) == nil)
        await fixture.environmentLoader.load()
        #expect(actions.newSessionUnavailableReason(fixture) == nil)
        fixture.close()
    }

    @Test func aFactInsideALinkedWorktreeFindsItsWorktree() {
        let inside = WorktreeFixtures.linked.appending(path: "Sources", directoryHint: .isDirectory)
        let fact = ProjectWorktreeFact(project: inside, context: WorktreeFixtures.context(linked: true))
        #expect(fact.isLinked)
        #expect(fact.worktreeFolder == WorktreeFixtures.linked)
        let main = ProjectWorktreeFact(project: WorktreeFixtures.main, context: WorktreeFixtures.context(linked: true))
        #expect(main.kind == .main)
    }
}

import CoreKit
import Foundation
@testable import Kite
import Testing

@MainActor
struct DiffTabViewModelTests {
    private func model(_ service: any GitDiffProviding, side: DiffTabSide = .unstaged) -> DiffTabViewModel {
        let url = URL(filePath: "/p/a.swift")
        let loader = DiffTabLoader(diff: service, text: FakeTextFileService(), repository: URL(filePath: "/p"))
        return DiffTabViewModel(
            key: DiffTabKey(path: GitRepositoryPath("a.swift"), side: side),
            url: url,
            loader: loader
        )
    }

    private func firstRemovedText(_ model: DiffTabViewModel) -> String? {
        model.content.document?.unified.rows.first { $0.kind == .removed }?.text
    }

    @Test func aStaleResultNeverOverwritesANewerOne() async {
        let service = ScriptedGitDiffService(results: [DiffSample.oneLine, DiffSample.otherLine], held: [0])
        let model = model(service)
        let older = Task { await model.reload() }
        _ = await Poll.until { await service.calls == 1 }
        await model.reload() // Newer, finishes first.
        #expect(firstRemovedText(model) == "before")
        await service.release(0)
        await older.value
        #expect(firstRemovedText(model) == "before")
    }

    @Test func cancellingStopsTheLoadAndNothingLands() async {
        let service = ScriptedGitDiffService(results: [DiffSample.oneLine], held: [0])
        let model = model(service)
        let load = Task { await model.reload() }
        _ = await Poll.until { await service.calls == 1 }
        model.cancel()
        await load.value
        #expect(model.content == .loading)
        #expect(await service.cancelledCalls == 1)
        await model.reload()
        #expect(await service.calls == 1) // A closed tab never loads again.
    }

    @Test func refreshesAreDebouncedIntoOneLoad() async {
        let service = ScriptedGitDiffService(results: [DiffSample.oneLine])
        let model = model(service)
        model.isActive = true
        for _ in 0 ..< 5 {
            model.requestRefresh()
        }
        await model.waitUntilIdle()
        #expect(await service.calls == 1)
    }

    @Test func aTabNotOnScreenLoadsWhenShown() async {
        let service = ScriptedGitDiffService(results: [DiffSample.oneLine])
        let model = model(service)
        model.requestRefresh()
        await model.waitUntilIdle()
        #expect(await service.calls == 0)
        await model.showed()
        #expect(await service.calls == 1)
        await model.showed()
        #expect(await service.calls == 1) // Not stale any more.
    }

    @Test func anUnchangedResultLeavesTheDocumentAlone() async {
        let service = ScriptedGitDiffService(results: [DiffSample.oneLine])
        let model = model(service)
        await model.reload()
        let content = model.content
        await model.reload()
        #expect(model.content == content)
    }

    @Test func serviceErrorsShowInTheTab() async {
        let service = FakeGitDiffService()
        await service.setResult(.failure(.notARepository))
        let model = model(service)
        await model.reload()
        #expect(model.content.body == .failed(GitError.notARepository.errorDescription ?? ""))
    }

    @Test(arguments: [
        (DiffTabSide.unstaged, DiffChipAction.stage),
        (.untracked, .stage),
        (.staged, .unstage),
        (.conflicted, .markResolved),
    ])
    func chipFollowsTheSide(side: DiffTabSide, action: DiffChipAction) async {
        let service = ScriptedGitDiffService(results: [DiffSample.oneLine])
        let model = model(service, side: side)
        await model.reload()
        if side != .conflicted {
            #expect(model.chip == action)
        }
        #expect(DiffChipAction(side: side) == action)
    }

    /// UX2-42, review B-m7: while the file's content still has conflict regions the chip names them and still runs (the
    /// Changes model asks first); once they are gone it names nothing.
    @Test func markResolvedNamesTheMarkersLeftAndStillRuns() async {
        let url = URL(filePath: "/p/a.swift")
        let text = FakeTextFileService()
        let conflicted = "<<<<<<< HEAD\na\n=======\nb\n>>>>>>> x\n"
        text.setText(conflicted, at: url, fingerprint: FakeTextFileService.fingerprint(1))
        let loader = DiffTabLoader(diff: FakeGitDiffService(), text: text, repository: URL(filePath: "/p"))
        let model = DiffTabViewModel(
            key: DiffTabKey(path: GitRepositoryPath("a.swift"), side: .conflicted), url: url, loader: loader
        )
        var ran: [DiffChipAction] = []
        model.onChip = { action, _ in ran.append(action) }
        await model.reload()
        #expect(model.chip == .markResolved)
        #expect(model.content.remainingConflicts == 1)
        #expect(model.conflictsBeforeMarking == 1)
        model.performChip()
        #expect(ran == [.markResolved])

        text.setText("a\n", at: url, fingerprint: FakeTextFileService.fingerprint(2))
        await model.reload()
        #expect(model.conflictsBeforeMarking == nil)
    }

    @Test(arguments: ["en", "vi"])
    func theMarkResolvedTextsCountTheConflicts(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let tooltip = DiffChipText.markResolvedBlocked(3, bundle: bundle, locale: locale)
        let message = DiffChipText.confirmMessage(3, bundle: bundle, locale: locale)
        let title = DiffChipText.confirmTitle(bundle: bundle, locale: locale)
        #expect(tooltip.contains("3") && message.contains("3"))
        if language == "en" {
            #expect(DiffChipText.markResolvedBlocked(1, bundle: bundle, locale: locale)
                == "1 conflict remains in this file.")
            #expect(title == "Mark resolved anyway?")
        } else {
            #expect(tooltip == "Tệp còn 3 xung đột.")
            #expect(title == "Vẫn đánh dấu đã xử lý?")
        }
    }

    @Test func noChipWithNoChanges() async {
        let service = FakeGitDiffService()
        let model = model(service)
        await model.reload()
        #expect(model.chip == nil)
    }
}

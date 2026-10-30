import CoreKit
import Foundation
@testable import Kite
import Testing

/// Closing tabs: the dirty-close question, which tab becomes active, Close Others / Close Tabs to the Right, and the
/// one question for every dirty tab when the window closes or the app quits.
@MainActor
struct EditorTabsCloseTests {
    private typealias Fixture = EditorTabsFixture

    /// `a`, `b`, `c` open (permanent), `b` typed into (dirty) and active.
    private func dirtyMiddle() async throws -> (Fixture, HostedEditor) {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        try await fixture.tabs.activate(fixture.tab("b.swift").id)
        let hosted = try fixture.type("x", into: "b.swift")
        #expect(try fixture.tab("b.swift").isDirty)
        return (fixture, hosted)
    }

    /// Starts `close` and waits until the question is on screen.
    private func closeAndWaitForPrompt(
        _ fixture: Fixture,
        _ close: @escaping @MainActor () async -> Void
    ) async -> Task<Void, Never> {
        let task = Task { await close() }
        #expect(await Poll.until { fixture.prompter.prompt != nil })
        return task
    }

    // MARK: One tab

    @Test func cleanTabClosesWithoutAsking() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift"])
        #expect(try await fixture.tabs.close(fixture.tab("b.swift").id))
        #expect(fixture.prompter.prompt == nil)
        #expect(fixture.strip == ["a.swift"])
    }

    @Test func dirtyCloseSaveWritesThenCloses() async throws {
        let (fixture, hosted) = try await dirtyMiddle()
        defer { hosted.close() }
        let id = try fixture.tab("b.swift").id
        let task = await closeAndWaitForPrompt(fixture) { await fixture.tabs.close(id) }
        #expect(fixture.prompter.prompt?.fileNames == ["b.swift"])
        #expect(fixture.prompter.prompt?.reason == .closeTab)
        fixture.prompter.answer(.save)
        await task.value
        #expect(fixture.service.saves.map(\.text) == ["xb.swift\n"])
        #expect(fixture.strip == ["a.swift", "c.swift"])
    }

    @Test func dirtyCloseDontSaveClosesWithoutWriting() async throws {
        let (fixture, hosted) = try await dirtyMiddle()
        defer { hosted.close() }
        let id = try fixture.tab("b.swift").id
        let task = await closeAndWaitForPrompt(fixture) { await fixture.tabs.close(id) }
        fixture.prompter.answer(.dontSave)
        await task.value
        #expect(fixture.service.saves.isEmpty)
        #expect(fixture.strip == ["a.swift", "c.swift"])
    }

    @Test func dirtyCloseCancelKeepsTheTab() async throws {
        let (fixture, hosted) = try await dirtyMiddle()
        defer { hosted.close() }
        let id = try fixture.tab("b.swift").id
        let task = await closeAndWaitForPrompt(fixture) { await fixture.tabs.close(id) }
        fixture.prompter.answer(.cancel)
        await task.value
        #expect(fixture.strip == ["a.swift", "b.swift", "c.swift"])
        #expect(fixture.active == "b.swift")
        #expect(try fixture.tab("b.swift").isDirty)
    }

    @Test func dirtyCloseWithAFailedSaveKeepsTheTabAndShowsTheBanner() async throws {
        let (fixture, hosted) = try await dirtyMiddle()
        defer { hosted.close() }
        let failure = TextFileError.writeFailed(path: "/project/src/b.swift")
        fixture.service.setSaveResult(.failure(failure))
        let id = try fixture.tab("b.swift").id
        let task = await closeAndWaitForPrompt(fixture) { await fixture.tabs.close(id) }
        fixture.prompter.answer(.save)
        await task.value
        #expect(fixture.strip == ["a.swift", "b.swift", "c.swift"])
        #expect(fixture.errors.message == failure.errorDescription)
    }

    // MARK: Activation after close

    @Test func closingTheActiveTabActivatesTheRightThenTheLeftThenNone() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        try await fixture.tabs.activate(fixture.tab("b.swift").id)
        #expect(await fixture.tabs.closeActive())
        #expect(fixture.active == "c.swift", "the right neighbour")
        #expect(await fixture.tabs.closeActive())
        #expect(fixture.active == "a.swift", "no right neighbour: the left one")
        #expect(await fixture.tabs.closeActive())
        #expect(fixture.tabs.activeTabID == nil)
        #expect(fixture.strip.isEmpty)
        #expect(await fixture.tabs.closeActive() == false, "nothing to close")
    }

    @Test func closingAnInactiveTabKeepsTheActiveOne() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        #expect(try await fixture.tabs.close(fixture.tab("a.swift").id))
        #expect(fixture.active == "c.swift")
    }

    @Test func closingTheLastTabShowsTheSelectionsGetInfo() async {
        let fixture = Fixture()
        fixture.tabs.currentSelection = { Fixture.folder }
        await fixture.open(["a.swift"])
        #expect(await fixture.tabs.closeActive())
        #expect(fixture.detail.content != .none)
        fixture.tabs.currentSelection = { nil }
        await fixture.open(["b.swift"])
        #expect(await fixture.tabs.closeActive())
        #expect(fixture.detail.content == .none, "no selection: the project summary")
    }

    // MARK: Groups

    @Test func closeOthersClosesCleanTabsAndAsksOnceForTheDirtyOnes() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift", "d.swift"])
        let hostedA = try fixture.type("x", into: "a.swift")
        let hostedC = try fixture.type("y", into: "c.swift")
        defer {
            hostedA.close()
            hostedC.close()
        }
        let keep = try fixture.tab("b.swift").id
        let task = await closeAndWaitForPrompt(fixture) { await fixture.tabs.closeOthers(keep) }
        #expect(fixture.strip == ["a.swift", "b.swift", "c.swift"], "the clean tab closed before the question")
        #expect(fixture.prompter.prompt?.fileNames == ["a.swift", "c.swift"])
        fixture.prompter.answer(.cancel)
        await task.value
        #expect(fixture.strip == ["a.swift", "b.swift", "c.swift"], "Cancel keeps every dirty tab")

        let again = await closeAndWaitForPrompt(fixture) { await fixture.tabs.closeOthers(keep) }
        fixture.prompter.answer(.save)
        await again.value
        #expect(fixture.service.saves.map(\.url) == [Fixture.file("a.swift"), Fixture.file("c.swift")])
        #expect(fixture.strip == ["b.swift"])
        #expect(fixture.active == "b.swift")
    }

    @Test func closeTabsToTheRightLeavesTheLeftOnes() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift", "d.swift"])
        let hosted = try fixture.type("x", into: "d.swift")
        defer { hosted.close() }
        let anchor = try fixture.tab("b.swift").id
        let task = await closeAndWaitForPrompt(fixture) { await fixture.tabs.closeTabsToTheRight(anchor) }
        #expect(fixture.prompter.prompt?.fileNames == ["d.swift"])
        fixture.prompter.answer(.dontSave)
        await task.value
        #expect(fixture.strip == ["a.swift", "b.swift"])
        #expect(fixture.service.saves.isEmpty)
        #expect(fixture.active == "b.swift", "the active tab closed: its left neighbour")
    }

    @Test func closeGroupWithAFailedSaveKeepsTheUnsavedTabs() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        let hostedB = try fixture.type("x", into: "b.swift")
        let hostedC = try fixture.type("y", into: "c.swift")
        defer {
            hostedB.close()
            hostedC.close()
        }
        fixture.service.setSaveResult(.failure(.writeFailed(path: "/project/src/b.swift")))
        let keep = try fixture.tab("a.swift").id
        let task = await closeAndWaitForPrompt(fixture) { await fixture.tabs.closeOthers(keep) }
        fixture.prompter.answer(.save)
        await task.value
        #expect(fixture.strip == ["a.swift", "b.swift", "c.swift"], "saving stopped at the first failure")
        #expect(fixture.service.saves.count == 1)
        #expect(fixture.errors.message != nil)
    }

    // MARK: Window close / quit

    @Test func closingAllAsksOnceListingEveryDirtyFile() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift", "c.swift"])
        let hostedA = try fixture.type("x", into: "a.swift")
        let hostedC = try fixture.type("y", into: "c.swift")
        defer {
            hostedA.close()
            hostedC.close()
        }
        for (choice, expected) in [(UnsavedChangesChoice.cancel, false), (.dontSave, true)] {
            let result = CallRecorder<Bool>()
            let task = await closeAndWaitForPrompt(fixture) {
                await result.record(fixture.tabs.confirmClosingAll(.quit))
            }
            #expect(fixture.prompter.prompt?.fileNames == ["a.swift", "c.swift"])
            #expect(fixture.prompter.prompt?.reason == .quit)
            #expect(fixture.prompter.prompt?.isMultiple == true)
            fixture.prompter.answer(choice)
            await task.value
            #expect(result.values == [expected])
        }
        #expect(fixture.service.saves.isEmpty)
    }

    @Test func closingAllSaveAllSavesEachAndAFailureStops() async throws {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift"])
        let hostedA = try fixture.type("x", into: "a.swift")
        let hostedB = try fixture.type("y", into: "b.swift")
        defer {
            hostedA.close()
            hostedB.close()
        }
        fixture.service.setSaveResult(.failure(.writeFailed(path: "/project/src/a.swift")))
        let failed = CallRecorder<Bool>()
        let first = await closeAndWaitForPrompt(fixture) {
            await failed.record(fixture.tabs.confirmClosingAll(.closeWindow))
        }
        fixture.prompter.answer(.save)
        await first.value
        #expect(failed.values == [false], "a failed save keeps the window open")
        #expect(fixture.service.saves.count == 1, "stopped at the first failure")

        fixture.service.setSaveResult(.success(FakeTextFileService.fingerprint(5)))
        let saved = CallRecorder<Bool>()
        let second = await closeAndWaitForPrompt(fixture) {
            await saved.record(fixture.tabs.confirmClosingAll(.closeWindow))
        }
        fixture.prompter.answer(.save)
        await second.value
        #expect(saved.values == [true])
        #expect(!fixture.tabs.isDirty)
    }

    @Test func closingAllWithoutDirtyTabsDoesNotAsk() async {
        let fixture = Fixture()
        await fixture.open(["a.swift", "b.swift"])
        #expect(await fixture.tabs.confirmClosingAll(.closeWindow))
        #expect(fixture.prompter.prompt == nil)
    }
}

import CoreKit
import Foundation
@testable import Kite
import Testing

/// `ChatViewModel` over a fake reader and a fake locator: locating, deltas, states, follow-bottom, close.
@MainActor
struct ChatViewModelTests {
    private typealias F = ChatViewModelFixture

    @Test func openLocatesTheTranscriptAndReadsIt() async {
        let fixture = F()
        #expect(await fixture.openAndStream())
        #expect(fixture.chat.state == .showing)
        #expect(fixture.reader?.opened == [F.transcript])
        #expect(fixture.chat.workingFolder == F.folder)
    }

    @Test func deltasInsertUpdateRemoveAndReset() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        let chat = fixture.chat
        #expect(await fixture.send(ChatTranscriptDelta(inserted: [F.user("u1"), F.text("t1", "One")], reset: true)))
        #expect(chat.items.map(\.id) == ["u1", "t1"])
        #expect(await fixture.send(ChatTranscriptDelta(inserted: [F.text("t2", "Two")])))
        #expect(chat.items.map(\.id) == ["u1", "t1", "t2"])
        #expect(await fixture.send(ChatTranscriptDelta(updated: [F.text("t1", "One, longer")])))
        #expect(chat.items[1] == F.text("t1", "One, longer"))
        #expect(chat.revision(of: "t1") == 1)
        #expect(await fixture.send(ChatTranscriptDelta(removed: ["t1"])))
        #expect(chat.items.map(\.id) == ["u1", "t2"])
        #expect(chat.item("t2") == F.text("t2", "Two"), "the index follows a removal")
        #expect(await fixture.send(ChatTranscriptDelta(inserted: [F.user("u9")], reset: true, title: "Fix the gauge")))
        #expect(chat.items.map(\.id) == ["u9"])
        #expect(chat.title == "Fix the gauge")
    }

    @Test func theJournalTellsTheListWhatChanged() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        let chat = fixture.chat
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.user("u1")], reset: true))
        let seen = chat.journal.sequence
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.text("t1", "A"), F.text("t2", "B")]))
        _ = await fixture.send(ChatTranscriptDelta(updated: [F.user("u1", "Edited")]))
        #expect(chat.journal.changes(since: seen) == [.append(count: 2), .update("u1")])
    }

    @Test func newItemsFollowTheBottomOrRaiseThePill() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        let chat = fixture.chat
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.user("u1")], reset: true))
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.text("t1", "At the bottom")]))
        #expect(!chat.hasNewMessages, "following: no pill")
        chat.noteAtBottom(false)
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.text("t2", "While reading above")]))
        #expect(chat.hasNewMessages)
        let request = chat.scrollToBottomRequest
        chat.jumpToBottom()
        #expect(chat.scrollToBottomRequest == request + 1)
        #expect(!chat.hasNewMessages)
        chat.noteAtBottom(false)
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.text("t3", "Again")]))
        chat.noteAtBottom(true)
        #expect(!chat.hasNewMessages, "scrolling back down hides the pill")
    }

    @Test func notFoundListsTheFoldersThenARefreshFindsTheSession() async {
        let folders = [URL(filePath: "/config-a", directoryHint: .isDirectory)]
        let fixture = F(location: .notFound(foldersSearched: folders))
        await fixture.chat.open(for: fixture.source).value
        #expect(fixture.chat.state == .notFound(foldersSearched: folders))
        #expect(fixture.readerCount == 0, "nothing is read while not found")
        fixture.locator.set(.located(F.match, transcript: F.transcript))
        await fixture.chat.refresh(facts: nil)?.value
        #expect(fixture.chat.state == .showing)
        #expect(await Poll.until { fixture.reader?.opened == [F.transcript] })
    }

    @Test func aTabWithoutClaudeCodeIsNotAnAgentTab() async {
        let fixture = F()
        fixture.process = nil
        await fixture.chat.open(for: fixture.source).value
        #expect(fixture.chat.state == .notAgentTab)
        fixture.process = AgentProcessIdentity(pid: 7, startedAt: .distantPast, kind: .codex)
        await fixture.chat.refresh(facts: nil)?.value
        #expect(fixture.chat.state == .notAgentTab)
        #expect(fixture.locator.calls == 0)
    }

    @Test func aRemovedFileKeepsTheItemsShown() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.user("u1")], reset: true))
        fixture.reader?.send(.fileRemoved)
        #expect(await Poll.until { fixture.chat.state == .fileRemoved })
        #expect(fixture.chat.items.map(\.id) == ["u1"])
        #expect(fixture.chat.state.showsItems)
    }

    @Test func aMissingTranscriptIsItsOwnStateUnlessItemsWereShown() async {
        let fixture = F(location: .transcriptMissing(F.match))
        await fixture.chat.open(for: fixture.source).value
        #expect(fixture.chat.state == .transcriptMissing)
        fixture.locator.set(.located(F.match, transcript: F.transcript))
        await fixture.chat.refresh(facts: nil)?.value
        _ = await Poll.until { fixture.reader?.isStreaming == true }
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.user("u1")], reset: true))
        fixture.locator.set(.transcriptMissing(F.match))
        await fixture.chat.refresh(facts: nil)?.value
        #expect(fixture.chat.state == .fileRemoved)
        #expect(fixture.chat.items.map(\.id) == ["u1"])
    }

    @Test func aNewSessionInTheSameProcessSwitchesFiles() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        let first = fixture.reader
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.user("u1")], reset: true))
        let next = URL(filePath: "/config/projects/-work-demo/s2.jsonl")
        fixture.locator.set(.located(F.match, transcript: next))
        await fixture.chat.refresh(facts: nil)?.value
        #expect(await Poll.until { fixture.reader?.opened == [next] && fixture.reader?.isStreaming == true })
        #expect(await Poll.until { first?.closes == 1 })
        #expect(fixture.chat.items.isEmpty, "the old session's items leave")
        await fixture.chat.refresh(facts: nil)?.value
        #expect(fixture.readerCount == 2, "the same file is not opened again")
    }

    @Test func closeStopsReadingAndForgetsTheItems() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.user("u1")], reset: true))
        let reader = fixture.reader
        fixture.chat.close()
        #expect(fixture.chat.state == .closed)
        #expect(fixture.chat.items.isEmpty)
        #expect(await Poll.until { reader?.closes == 1 })
        reader?.send(.delta(ChatTranscriptDelta(inserted: [F.user("late")])))
        #expect(fixture.chat.items.isEmpty, "nothing is applied after close")
        #expect(fixture.chat.refresh(facts: nil) == nil, "a closed view does not locate")
    }

    @Test func historyNoticeFollowsTheResets() async {
        let fixture = F()
        _ = await fixture.openAndStream()
        let chat = fixture.chat
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.user("u2")], reset: true, truncatedBeforeOffset: 900))
        #expect(chat.history == .loadingEarlier)
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.user("u1"), F.user("u2")], reset: true))
        #expect(chat.history == nil)
        _ = await fixture.send(ChatTranscriptDelta(inserted: [F.user("u2")], reset: true, truncatedBeforeOffset: 64))
        #expect(chat.history == .truncated)
    }

    @Test func theFooterFollowsTheFacts() {
        let fixture = F()
        fixture.chat.refresh(facts: AgentSessionFacts(status: .working, currentTool: "Bash"))
        #expect(fixture.chat.working == ChatWorkingStatus(AgentSessionFacts(status: .working, currentTool: "Bash")))
        #expect(fixture.chat.working?.tool == "Bash")
        fixture.chat.refresh(facts: AgentSessionFacts(status: .idle))
        #expect(fixture.chat.working == nil)
    }
}

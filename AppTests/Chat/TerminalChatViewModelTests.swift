import CoreKit
import Foundation
@testable import Kite
import Testing

/// CHATVIEW P4: each tab's Chat — the toggle's availability, per-tab open state, maximize, Show in Terminal, a closed
/// tab closing its Chat (privacy ADR), the facts poll while Chat is open (Lead note a) and Choose Folder….
@MainActor
struct TerminalChatViewModelTests {
    @Test func theToggleActsOnlyOnAClaudeCodeTab() async {
        let fixture = await TerminalChatFixture()
        let chat = fixture.chat
        #expect(chat.availability(ofTab: fixture.claudeTab) == .available)
        #expect(chat.availability(ofTab: fixture.shellTab) == .notClaudeTab)
        #expect(chat.availability(ofTab: UUID()) == .noTab)
        #expect(chat.open(fixture.shellTab) == nil, "a shell tab opens nothing")
        chat.toggle(fixture.shellTab)
        #expect(chat.chats.isEmpty)
        let opened = await fixture.openClaudeChat()
        #expect(opened?.state == .showing)
        fixture.markClaude(false)
        #expect(chat.availability(ofTab: fixture.claudeTab) == .available, "an open Chat can still be closed")
        chat.toggle(fixture.claudeTab)
        #expect(chat.chats.isEmpty)
        #expect(opened?.state == .closed, "closing stops reading")
        #expect(chat.availability(ofTab: fixture.claudeTab) == .notClaudeTab)
    }

    @Test func eachTabRemembersItsOwnChat() async {
        let fixture = await TerminalChatFixture()
        let chat = fixture.chat
        fixture.terminal.select(id: fixture.claudeTab)
        chat.toggleSelected()
        #expect(chat.isSelectedOpen)
        fixture.terminal.select(id: fixture.shellTab)
        #expect(!chat.isSelectedOpen, "the other tab's Chat is closed")
        #expect(chat.selectedAvailability == .notClaudeTab)
        chat.toggleSelected()
        #expect(chat.chats.count == 1, "⌃⌘C on a shell tab does nothing")
        fixture.terminal.select(id: fixture.claudeTab)
        #expect(chat.isSelectedOpen, "coming back, the tab's Chat is still open")
        chat.closeAll()
    }

    @Test func closingTheTabClosesItsChat() async throws {
        let fixture = await TerminalChatFixture()
        let opened = try #require(await fixture.openClaudeChat())
        fixture.chat.toggleMaximized(fixture.claudeTab)
        fixture.terminal.closeTab(id: fixture.claudeTab)
        #expect(fixture.chat.chats.isEmpty)
        #expect(fixture.chat.maximizedTabIDs.isEmpty)
        #expect(opened.state == .closed)
        #expect(await Poll.until { (fixture.lastReader?.closes ?? 0) > 0 }, "the reader stops")
        #expect(fixture.chat.pollTask == nil, "no Chat open: no poll")
    }

    @Test func maximizeAndShowInTerminalBesideTheTerminal() async {
        let fixture = await TerminalChatFixture()
        let chat = fixture.chat
        let id = fixture.claudeTab
        chat.toggleMaximized(id)
        #expect(!chat.isMaximized(id), "nothing to maximize while closed")
        _ = await fixture.openClaudeChat()
        chat.toggleMaximized(id)
        #expect(chat.isMaximized(id))
        chat.showTerminal(id)
        #expect(!chat.isMaximized(id) && chat.isOpen(id), "Show in Terminal first restores the pane")
        chat.showTerminal(id)
        #expect(!chat.isOpen(id), "then closes it")
    }

    @Test func inPlaceOfTheTerminalHasNoMaximizeAndItsControlSwitches() async {
        let fixture = await TerminalChatFixture()
        let chat = fixture.chat
        let id = fixture.claudeTab
        fixture.settings.layout = .inPlaceOfTerminal
        #expect(fixture.tabs.settings.value(for: AppSettings.chatLayout) == .inPlaceOfTerminal, "typed and stored")
        chat.show(chat: true, inTab: id)
        #expect(chat.isOpen(id))
        chat.toggleMaximized(id)
        #expect(!chat.isMaximized(id))
        chat.show(chat: false, inTab: id)
        #expect(!chat.isOpen(id))
    }

    @Test func thePollHandsEachOpenChatItsFacts() async throws {
        let fixture = await TerminalChatFixture(pollSleep: { _ in try await Task.sleep(for: .milliseconds(5)) })
        fixture.facts.setFacts(
            AgentSessionFacts(status: .working, currentTool: "Bash"), pid: TerminalChatFixture.process.pid
        )
        let opened = try #require(await fixture.openClaudeChat())
        #expect(fixture.chat.pollTask != nil)
        #expect(await Poll.until { opened.working != nil }, "the footer follows without the menu bar")
        #expect(fixture.facts.reads.first?.process == TerminalChatFixture.process)
        let newTranscript = URL(filePath: "/config/projects/-work-demo/s2.jsonl")
        fixture.locator.set(.located(ChatViewModelFixture.match, transcript: newTranscript))
        #expect(await Poll.until { fixture.readerCount == 2 }, "/clear: the next round switches files")
        let poll = try #require(fixture.chat.pollTask)
        fixture.chat.close(fixture.claudeTab)
        #expect(fixture.chat.pollTask == nil)
        // A round that began before the close may still finish its read off the main actor: count from its end.
        await poll.value
        let reads = fixture.facts.reads.count
        try await Task.sleep(for: .milliseconds(50))
        #expect(fixture.facts.reads.count == reads, "nothing is read once the last Chat closed")
    }

    @Test func aRoundWithoutAnAgentGivesNoFacts() async throws {
        let fixture = await TerminalChatFixture()
        let opened = try #require(await fixture.openClaudeChat())
        fixture.sessions[0].agentProcessResult = nil
        await fixture.chat.refreshOpenChats()
        #expect(fixture.facts.reads.isEmpty)
        #expect(await Poll.until { opened.state == .notAgentTab }, "the agent ended: Chat says so and stops reading")
        fixture.chat.closeAll()
    }

    @Test func chooseFolderWritesTheTypedSettingAndLooksAgain() async throws {
        let fixture = await TerminalChatFixture()
        fixture.locator.set(.notFound(foldersSearched: [TerminalChatFixture.home.appending(path: ".claude")]))
        await fixture.chat.open(fixture.claudeTab)?.value
        let opened = try #require(fixture.chat.chat(forTab: fixture.claudeTab))
        #expect(opened.state == .notFound(foldersSearched: [TerminalChatFixture.home.appending(path: ".claude")]))
        let calls = fixture.locator.calls
        fixture.picker.result = URL(filePath: "/Users/sample/Library/Claude Work/", directoryHint: .isDirectory)
        fixture.locator.set(.located(ChatViewModelFixture.match, transcript: ChatViewModelFixture.transcript))
        await fixture.chat.chooseFolder(forTab: fixture.claudeTab).value
        #expect(
            fixture.tabs.settings.value(for: AppSettings.claudeConfigFolderOverride)
                == "/Users/sample/Library/Claude Work/"
        )
        #expect(fixture.settings.claudeFolderDisplayPath == "~/Library/Claude Work")
        #expect(fixture.locator.calls > calls, "looked again at once")
        #expect(opened.state == .showing)
        fixture.picker.result = nil
        await fixture.chat.chooseFolder(forTab: fixture.claudeTab).value
        #expect(fixture.settings.claudeFolderPath != nil, "cancelling keeps the folder")
        fixture.settings.resetClaudeFolder()
        #expect(fixture.tabs.settings.value(for: AppSettings.claudeConfigFolderOverride) == nil)
        #expect(fixture.settings.claudeFolderDisplayPath == nil)
        fixture.chat.closeAll()
    }
}

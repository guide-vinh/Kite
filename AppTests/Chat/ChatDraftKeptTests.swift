import CoreKit
import Foundation
@testable import Kite
import Testing

/// Audit 0.1.10 D3: an unsent Chat draft survives Show Terminal and the Terminal | Chat control, per tab, until it is
/// sent or emptied, or the tab closes.
@MainActor
struct ChatDraftKeptTests {
    private func inPlace() async -> TerminalChatFixture {
        let fixture = await TerminalChatFixture()
        fixture.settings.layout = .inPlaceOfTerminal
        return fixture
    }

    @Test func showTerminalKeepsTheDraft() async throws {
        let fixture = await inPlace()
        let chat = fixture.chat
        let id = fixture.claudeTab
        chat.show(chat: true, inTab: id)
        try #require(chat.composers[id]).draft = "half a thought"

        chat.revealTerminal(id)
        #expect(!chat.isOpen(id))
        chat.show(chat: true, inTab: id)
        #expect(chat.composers[id]?.draft == "half a thought")
        chat.closeAll()
    }

    @Test func theControlKeepsTheDraftAndAnEmptiedOneStaysEmpty() async throws {
        let fixture = await inPlace()
        let chat = fixture.chat
        let id = fixture.claudeTab
        chat.show(chat: true, inTab: id)
        try #require(chat.composers[id]).draft = "draft"
        chat.show(chat: false, inTab: id)
        chat.show(chat: true, inTab: id)
        #expect(chat.composers[id]?.draft == "draft")

        try #require(chat.composers[id]).draft = ""
        chat.toggle(id)
        chat.toggle(id)
        #expect(chat.composers[id]?.draft == "")
        #expect(chat.keptDrafts.isEmpty)
        chat.closeAll()
    }

    @Test func closingTheTabDropsItsDraft() async throws {
        let fixture = await inPlace()
        let chat = fixture.chat
        let id = fixture.claudeTab
        chat.show(chat: true, inTab: id)
        try #require(chat.composers[id]).draft = "secret"
        chat.show(chat: false, inTab: id)
        #expect(chat.keptDrafts[id] == "secret")

        fixture.terminal.closeTab(id: id)
        #expect(chat.keptDrafts.isEmpty)
    }
}

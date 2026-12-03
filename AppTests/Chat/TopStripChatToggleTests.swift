import Foundation
@testable import Kite
import Testing

/// LIVE018 (b): a Claude Code terminal in the editor area's strip has a Chat toggle of its own. The editor strip's
/// control acts on the editor area's active terminal (`ChatToggleControl(tabID:)`), while the panel's control acts on
/// the panel's selected tab (off for a shell); ⌃⌘C acts on the top terminal once it had the keyboard.
@MainActor
struct TopStripChatToggleTests {
    @Test func theTopStripsControlActsOnItsTerminalWhileThePanelsIsOff() async {
        let fixture = await TerminalChatFixture()
        let chat = fixture.chat
        let terminal = fixture.terminal
        #expect(terminal.moveToEditorArea(id: fixture.claudeTab) != nil)
        terminal.editorAreaActivated(fixture.claudeTab)
        #expect(terminal.selectedTabID == fixture.shellTab)

        #expect(chat.availability(ofTab: terminal.selectedTabID) == .notClaudeTab, "the panel's control: a shell")
        let top = terminal.editorAreaActiveTabID
        #expect(top == fixture.claudeTab)
        #expect(chat.availability(ofTab: top) == .available, "the editor strip's control: the Claude terminal")

        chat.toggle(fixture.claudeTab) // The editor strip's control.
        #expect(chat.isOpen(fixture.claudeTab))
        #expect(!chat.isSelectedOpen, "the panel's tab has no Chat")
        chat.toggle(fixture.claudeTab)
        #expect(!chat.isOpen(fixture.claudeTab))
        chat.closeAll()
    }

    @Test func controlChatActsOnTheTopTerminalOnceItHadTheKeyboard() async {
        let fixture = await TerminalChatFixture()
        let chat = fixture.chat
        let terminal = fixture.terminal
        terminal.moveToEditorArea(id: fixture.claudeTab)
        terminal.editorAreaActivated(fixture.claudeTab)
        terminal.updateFocus(tabID: fixture.claudeTab, isFocused: true)

        #expect(chat.actingAvailability == .available)
        chat.toggleActing()
        #expect(chat.isOpen(fixture.claudeTab))
        chat.toggleActing()
        #expect(!chat.isOpen(fixture.claudeTab))
        chat.closeAll()
    }

    @Test func noActiveTopTerminalLeavesTheControlOff() async {
        let fixture = await TerminalChatFixture()
        #expect(fixture.chat.availability(ofTab: fixture.terminal.editorAreaActiveTabID) == .noTab)
    }
}

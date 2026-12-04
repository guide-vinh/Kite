import CoreKit
import Foundation
@testable import Kite
import Testing

/// CHATSEND: the composer of an open Chat sends into its tab's own (fake) terminal session through the terminal's
/// Claude Code prompt path: one paste, then Return; Stop presses Esc; nothing is typed unless Claude Code runs in the
/// tab's foreground (the draft comes back with an error); "Sending…" lasts until the transcript shows a newer prompt.
@MainActor
struct ChatComposerViewModelTests {
    private typealias F = ChatViewModelFixture

    /// An open Chat on the fixture's Claude tab, whose session's probe sees Claude Code (or nothing) in the foreground.
    private func openComposer(
        claudeInForeground: Bool = true
    ) async throws -> (TerminalChatFixture, ChatComposerViewModel, ChatViewModel) {
        let fixture = await TerminalChatFixture()
        fixture.sessions[0].foregroundActivityResult = claudeInForeground
            ? .running(processNames: ["claude"], includesClaude: true) : .idle
        let chat = try #require(await fixture.openClaudeChat())
        let composer = try #require(fixture.chat.composer(forTab: fixture.claudeTab))
        return (fixture, composer, chat)
    }

    @Test func openingTheChatMakesAComposerThatAsksForTheKeyboard() async throws {
        let (fixture, composer, _) = try await openComposer()
        #expect(composer.focusRequest == 1)
        #expect(fixture.chat.composer(forTab: fixture.shellTab) == nil)
        fixture.chat.close(fixture.claudeTab)
        #expect(fixture.chat.composer(forTab: fixture.claudeTab) == nil, "it closes with the Chat")
    }

    @Test func sendPastesTheMessageThenPressesReturnInItsOwnTab() async throws {
        let (fixture, composer, _) = try await openComposer()
        composer.draft = "  First line\nSecond line\n"
        let task = try #require(composer.send(activity: .idle, lastPromptID: nil))
        #expect(composer.draft.isEmpty, "the field empties at once")
        #expect(composer.isSending(lastPromptID: nil))
        await task.value
        #expect(fixture.sessions[0].inputs == [.text("First line\nSecond line"), .key(.returnKey)])
        #expect(fixture.sessions[1].inputs.isEmpty, "never another tab")
        #expect(composer.error == nil)
        fixture.chat.closeAll()
    }

    @Test func nothingIsTypedWithoutClaudeCodeInTheForeground() async throws {
        let (fixture, composer, _) = try await openComposer(claudeInForeground: false)
        composer.draft = "hello"
        await composer.send(activity: .idle, lastPromptID: nil)?.value
        #expect(fixture.sessions[0].inputs.isEmpty)
        #expect(composer.error == .claudeNotRunning)
        #expect(composer.draft == "hello", "the draft comes back")
        #expect(!composer.isSending(lastPromptID: nil))
        composer.dismissError()
        #expect(composer.error == nil)
        fixture.chat.closeAll()
    }

    @Test func aProgramWithoutBracketedPasteGetsNothing() async throws {
        let (fixture, composer, _) = try await openComposer()
        fixture.sessions[0].isBracketedPasteOn = false
        composer.draft = "two\nlines"
        await composer.send(activity: .idle, lastPromptID: nil)?.value
        #expect(fixture.sessions[0].inputs.isEmpty, "no paste that would ask first, and no Return ahead of it")
        #expect(composer.error == .pasteNotBracketed)
        #expect(composer.draft == "two\nlines")
        fixture.chat.closeAll()
    }

    @Test func theRulesGateSending() async throws {
        let (fixture, composer, _) = try await openComposer()
        composer.draft = "  "
        #expect(composer.send(activity: .idle, lastPromptID: nil) == nil, "blank")
        composer.draft = "hello"
        #expect(composer.send(activity: .waitingForChoice, lastPromptID: nil) == nil, "a menu is up in the terminal")
        #expect(composer.send(activity: .noSession, lastPromptID: nil) == nil)
        #expect(fixture.sessions[0].inputs.isEmpty && composer.draft == "hello")
        await composer.send(activity: .working, lastPromptID: nil)?.value
        #expect(fixture.sessions[0].inputs.count == 2, "while working the message is queued by Claude Code")
        fixture.chat.closeAll()
    }

    @Test func stopPressesEscapeAndSaysWhenItCannot() async throws {
        let (fixture, composer, _) = try await openComposer()
        await composer.stop().value
        #expect(fixture.sessions[0].inputs == [.key(.escape)])
        fixture.sessions[0].foregroundActivityResult = .idle
        await composer.stop().value
        #expect(fixture.sessions[0].inputs == [.key(.escape)])
        #expect(composer.error == .stopNotSent)
        fixture.chat.closeAll()
    }

    @Test func sendingLastsUntilTheTranscriptShowsANewerPrompt() async throws {
        let (fixture, composer, chat) = try await openComposer()
        fixture.lastReader?.send(.delta(ChatTranscriptDelta(inserted: [F.user("u1", "earlier")])))
        #expect(await Poll.until { chat.lastUserPromptID == "u1" })
        composer.draft = "next"
        await composer.send(activity: .idle, lastPromptID: chat.lastUserPromptID)?.value
        #expect(composer.isSending(lastPromptID: chat.lastUserPromptID))
        fixture.lastReader?.send(.delta(ChatTranscriptDelta(inserted: [F.user("u2", "next")])))
        #expect(await Poll.until { chat.lastUserPromptID == "u2" })
        #expect(!composer.isSending(lastPromptID: chat.lastUserPromptID), "no duplicate: the transcript's row shows")
        fixture.chat.closeAll()
    }

    @Test func sendingEndsAfterTheTimeoutWhenThePromptIsQueued() async {
        let sleeps = SleepLog()
        let composer = ChatComposerViewModel(actions: .init(
            insert: { _ in .pasted }, press: { _ in true },
            sleep: { duration in await sleeps.append(duration) },
            saveImage: { _, _ in URL(filePath: "/tmp/unused.png") }
        ))
        composer.draft = "queued"
        await composer.send(activity: .working, lastPromptID: "u1")?.value
        #expect(await Poll.until { !composer.isSending(lastPromptID: "u1") })
        #expect(await sleeps.values == [Timing.chatComposerReturnDelay, Timing.chatComposerSendingTimeout])
    }

    /// IW.chatdrop (hosted run 47397990396): Show Terminal right after ↩ closed the Chat while the composer waited
    /// before its Return; the paste stayed at the prompt, unsent. A started send always ends with its Return.
    @Test func closingTheChatDuringASendStillPressesReturn() async throws {
        let (fixture, composer, _) = try await openComposer()
        composer.draft = "Describe this image"
        let task = try #require(composer.send(activity: .idle, lastPromptID: nil))
        fixture.chat.close(fixture.claudeTab)
        await task.value
        #expect(fixture.sessions[0].inputs == [.text("Describe this image"), .key(.returnKey)])
        #expect(composer.error == nil)
    }

    @Test func returnWaitsForThePasteToBeAnswered() async throws {
        let (fixture, composer, _) = try await openComposer()
        fixture.sessions[0].answersInsertWithOutput = false
        composer.draft = "hello"
        let task = try #require(composer.send(activity: .idle, lastPromptID: nil))
        #expect(await Poll.until { fixture.sessions[0].inputs == [.text("hello")] })
        try await Task.sleep(for: Timing.chatComposerReturnDelay * 2)
        #expect(fixture.sessions[0].inputs == [.text("hello")], "no Return before the program printed")
        fixture.sessions[0].simulateAgentSignal(.output)
        await task.value
        #expect(fixture.sessions[0].inputs == [.text("hello"), .key(.returnKey)])
        fixture.chat.closeAll()
    }

    @Test func closingForgetsTheDraft() async throws {
        let (fixture, composer, _) = try await openComposer()
        composer.draft = "unsent"
        fixture.chat.close(fixture.claudeTab)
        #expect(composer.draft.isEmpty)
    }
}

/// The durations a fake sleep was asked for, in order (it returns at once).
private actor SleepLog {
    private(set) var values: [Duration] = []

    func append(_ duration: Duration) {
        values.append(duration)
    }
}

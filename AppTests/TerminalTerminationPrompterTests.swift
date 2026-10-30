import Foundation
@testable import Kite
import Testing

/// The Terminate / Cancel question: one pending question at a time; a dismissal cancels.
@MainActor
struct TerminalTerminationPrompterTests {
    private static func prompt(_ scope: TerminalTerminationPrompt.Scope) -> TerminalTerminationPrompt {
        TerminalTerminationPrompt(
            scope: scope,
            entries: [TerminalBusyTab(tabID: UUID(), title: "zsh", processNames: ["claude"])]
        )
    }

    @Test func answerResumesTheQuestion() async {
        let prompter = TerminalTerminationPrompter()
        let question = Task { await prompter.ask(Self.prompt(.tab)) }
        #expect(await Poll.until { prompter.prompt != nil })
        prompter.answer(true)
        #expect(await question.value)
        #expect(prompter.prompt == nil)
    }

    @Test func newerQuestionCancelsThePendingOne() async {
        let prompter = TerminalTerminationPrompter()
        let first = Task { await prompter.ask(Self.prompt(.tab)) }
        #expect(await Poll.until { prompter.prompt?.scope == .tab })
        let second = Task { await prompter.ask(Self.prompt(.window)) }
        #expect(await first.value == false)
        #expect(await Poll.until { prompter.prompt?.scope == .window })
        prompter.answer(true)
        #expect(await second.value)
    }

    @Test func dismissalCancels() async throws {
        let prompter = TerminalTerminationPrompter()
        let question = Task { await prompter.ask(Self.prompt(.quit)) }
        #expect(await Poll.until { prompter.prompt != nil })
        let id = try #require(prompter.prompt?.id)
        prompter.dismissed(UUID())
        #expect(prompter.prompt?.id == id, "a stale dismissal leaves the current question")
        prompter.dismissed(id)
        #expect(await question.value == false)
        #expect(prompter.prompt == nil)
    }
}

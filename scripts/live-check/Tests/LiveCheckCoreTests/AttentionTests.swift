import CoreGraphics
@testable import LiveCheckCore
import Testing

struct AttentionRowsSpecTests {
    private func row(_ name: String, _ state: String) -> L2MenuBarRow {
        L2MenuBarRow(agent: "Claude Code", project: "ahead", name: name, state: state, time: "now", branch: "main")
    }

    @Test func parsesNamesAndStates() {
        let spec = AttentionRowsSpec("beta=Needs you; alpha=Working; gamma")
        #expect(spec?.entries == [
            .init(name: "beta", state: "Needs you"), .init(name: "alpha", state: "Working"),
            .init(name: "gamma", state: nil),
        ])
        #expect(spec?.text == "beta=Needs you; alpha=Working; gamma")
    }

    @Test func noneIsAnEmptyList() {
        #expect(AttentionRowsSpec("none")?.entries == [])
        #expect(AttentionRowsSpec("none")?.matches([]) == true)
        #expect(AttentionRowsSpec("none")?.matches([row("beta", "Idle")]) == false)
    }

    @Test func refusesAnEntryWithoutAName() {
        #expect(AttentionRowsSpec("=Working") == nil)
        #expect(AttentionRowsSpec("") == nil)
    }

    @Test func matchesOrderAndStatePrefix() throws {
        let spec = try #require(AttentionRowsSpec("beta=Needs you; alpha=Working"))
        #expect(spec.matches([row("beta", "Needs you"), row("alpha", "Working, 40%")]))
        #expect(!spec.matches([row("alpha", "Working"), row("beta", "Needs you")]))
        #expect(!spec.matches([row("beta", "Idle"), row("alpha", "Working")]))
        #expect(!spec.matches([row("beta", "Needs you")]))
    }

    @Test func describesRowsRead() {
        #expect(AttentionRowsSpec.describe([row("beta", "Needs you")]) == "beta=Needs you")
        #expect(AttentionRowsSpec.describe([]) == "none")
    }
}

struct AttentionFocusJudgeTests {
    private let window = CGRect(x: 0, y: 0, width: 1000, height: 700)
    private let judge = AttentionFocusJudge(marker: "--name beta")

    private func reading(
        terminal: Bool = true, text: String = "% claude --name beta", frame: CGRect? = CGRect(
            x: 0,
            y: 400,
            width: 1000,
            height: 300
        ),
        board: Bool = false
    ) -> AttentionFocusJudge.Reading {
        .init(
            focusIsTerminal: terminal, terminalText: text, terminalFrame: frame, windowFrame: window,
            selectedTabs: ["Claude Code"], boardShows: board
        )
    }

    @Test func acceptsTheShownFocusedTerminal() {
        #expect(judge.problem(in: reading()) == nil)
    }

    @Test func namesWhatIsWrong() {
        #expect(judge.problem(in: reading(board: true)) == "the sessions board card still shows")
        #expect(judge.problem(in: reading(terminal: false)) == "the keyboard is not in a terminal")
        #expect(judge.problem(in: reading(text: "% claude --name alpha"))?.contains("does not show") == true)
        #expect(judge.problem(in: reading(frame: CGRect(x: 0, y: 690, width: 1000, height: 10)))?
            .contains("not shown") == true)
        #expect(judge.problem(in: reading(frame: CGRect(x: 0, y: 800, width: 1000, height: 300)))?
            .contains("not shown") == true)
        #expect(judge.problem(in: reading(frame: nil))?.contains("not shown") == true)
    }

    @Test func keyboardArrivalAndBudget() {
        #expect(judge.keyboardArrived(focusIsTerminal: true, terminalText: "x --name beta"))
        #expect(!judge.keyboardArrived(focusIsTerminal: false, terminalText: "x --name beta"))
        #expect(!judge.keyboardArrived(focusIsTerminal: true, terminalText: "x --name alpha"))
        #expect(judge.keyboardArrived(focusIsTerminal: true, terminalText: "x --name be\nta"), "a soft wrap")
        #expect(!judge.keyboardArrived(focusIsTerminal: true, terminalText: "x --name alp\nha"))
        #expect(AttentionFocusJudge.withinBudget(.milliseconds(100), budget: Limits.attentionJumpBudget))
        #expect(!AttentionFocusJudge.withinBudget(.milliseconds(101), budget: Limits.attentionJumpBudget))
    }
}

struct CopyHookPolicyTests {
    private let hosted = ["RUNNER_ENVIRONMENT": "github-hosted", "GITHUB_ACTIONS": "true"]

    @Test func backgroundAlwaysUsesTheHook() {
        #expect(CopyHookPolicy.usesHook(mode: .background, environment: [:]))
    }

    @Test func classicUsesItOnlyOnAHostedRunner() {
        #expect(CopyHookPolicy.usesHook(mode: .classic, environment: hosted))
        #expect(!CopyHookPolicy.usesHook(mode: .classic, environment: [:]))
        #expect(!CopyHookPolicy.usesHook(
            mode: .classic,
            environment: ["RUNNER_ENVIRONMENT": "self-hosted", "GITHUB_ACTIONS": "true"]
        ))
        #expect(!CopyHookPolicy.usesHook(mode: .classic, environment: ["RUNNER_ENVIRONMENT": "github-hosted"]))
    }
}

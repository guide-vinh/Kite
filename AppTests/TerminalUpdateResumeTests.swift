import CoreKit
import Foundation
@testable import Kite
import Testing

/// AUTORESUME: after an update relaunch the restored tabs the marker names resume their sessions on their own (the
/// offer's line, one tab after the other, only once each shell is ready); a tab that ran no agent is never typed into;
/// with the setting off they only offer Resume; Resume All takes every offer. Fakes only: no shell, no agent CLI.
@MainActor
struct TerminalUpdateResumeTests {
    private nonisolated static let id = "0b6f2c1e-4a1d-4c3e-9a51-7d2f3e8b9c10"
    private let fixture = TerminalTestFixture()
    private let pacing = UpdateRelaunchResumes.Pacing(
        firstDelay: .milliseconds(30), stagger: .milliseconds(20), retryInterval: .milliseconds(10), readinessChecks: 3
    )

    /// Records each wait (and what was typed by then) and returns at once; `beforeEach` runs before it returns.
    @MainActor
    final class Sleeper {
        private(set) var waits: [Duration] = []
        var beforeEach: (@MainActor () -> Void)?

        func sleep(_ duration: Duration) async -> Bool {
            waits.append(duration)
            beforeEach?()
            await Task.yield()
            return true
        }
    }

    private static func record(_ agent: TerminalAgentResume?) -> TerminalTabRecord {
        TerminalTabRecord(customName: nil, folder: nil, agent: agent)
    }

    private static let claude = TerminalAgentResume(kind: .claude, sessionID: id)
    private static let codex = TerminalAgentResume(kind: .codex, sessionID: id)

    /// Restores `records` with `resumes` in the memory.
    private func restoredPanel(
        _ records: [TerminalTabRecord], resumes: UpdateRelaunchResumes
    ) async -> TerminalTabsViewModel {
        let stored = TerminalTabsRecord(project: fixture.projectRoot, tabs: records, selectedIndex: 0)
        fixture.settings.set([stored], for: AppSettings.terminalOpenTabs)
        await fixture.loader.load()
        var memory = fixture.memory()
        memory.updateResumes = resumes
        let viewModel = fixture.makeViewModel(memory: memory)
        await viewModel.activate()
        return viewModel
    }

    private func resumes(_ indexes: [(Int, TerminalAgentKind)], sleeper: Sleeper) -> UpdateRelaunchResumes {
        UpdateRelaunchResumes(
            entries: indexes.map { .init(project: fixture.projectRoot, tabIndex: $0.0, agentKind: $0.1.rawValue) },
            pacing: pacing,
            sleep: { await sleeper.sleep($0) }
        )
    }

    private func simulateOutput(in viewModel: TerminalTabsViewModel) {
        viewModel.tabs.forEach { fixture.session(of: $0)?.simulateAgentSignal(.output) }
    }

    /// Every shell's first output (the sessions made so far, in restore order).
    private func simulateOutputEverywhere() {
        fixture.sessionProvider.sessions.forEach { $0.simulateAgentSignal(.output) }
    }

    private func typed(_ viewModel: TerminalTabsViewModel) -> [[String]] {
        viewModel.tabs.map { fixture.session(of: $0)?.typedLines ?? [] }
    }

    @Test func theMarkedAgentTabsResumeInStripOrderStaggered() async {
        let sleeper = Sleeper()
        let resumes = resumes([(2, .codex), (0, .claude), (1, .claude)], sleeper: sleeper)
        var snapshots: [[[String]]] = []
        sleeper.beforeEach = {
            snapshots.append(fixture.sessionProvider.sessions.map(\.typedLines))
            simulateOutputEverywhere()
        }
        let viewModel = await restoredPanel(
            [Self.record(Self.claude), Self.record(nil), Self.record(Self.codex)], resumes: resumes
        )
        #expect(await Poll.until { typed(viewModel)[2].count == 1 })
        #expect(typed(viewModel) == [["claude --resume \(Self.id)"], [], ["codex resume \(Self.id)"]])
        #expect(sleeper.waits == [pacing.firstDelay, pacing.stagger], "the first delay, then one stagger per tab")
        #expect(snapshots.last == [["claude --resume \(Self.id)"], [], []], "the second tab waits for the first")
        #expect(viewModel.tabs.allSatisfy { viewModel.resumeOffer(ofTab: $0.id) == nil }, "the offers are taken")
        viewModel.terminateAll()
    }

    @Test func aTabThatRanNoAgentIsNeverTypedInto() async throws {
        let sleeper = Sleeper()
        let viewModel = await restoredPanel(
            [Self.record(nil), Self.record(Self.claude)], resumes: resumes([(0, .claude)], sleeper: sleeper)
        )
        simulateOutput(in: viewModel)
        try await Task.sleep(for: .milliseconds(50)) // Time for a resume that must not start.
        #expect(typed(viewModel) == [[], []])
        #expect(sleeper.waits.isEmpty, "nothing to resume: no task")
        #expect(viewModel.resumeOffer(ofTab: viewModel.tabs[1].id) == Self.claude, "the other tab keeps its offer")
        viewModel.terminateAll()
    }

    @Test func withTheSettingOffTheTabsOnlyOfferResume() async throws {
        fixture.settings.set(false, for: AppSettings.resumesAgentsAfterUpdate)
        let sleeper = Sleeper()
        let resumes = resumes([(0, .claude)], sleeper: sleeper)
        let viewModel = await restoredPanel([Self.record(Self.claude)], resumes: resumes)
        simulateOutput(in: viewModel)
        try await Task.sleep(for: .milliseconds(50)) // Time for a resume that must not start.
        #expect(typed(viewModel) == [[]])
        #expect(sleeper.waits.isEmpty)
        #expect(viewModel.resumeOffer(ofTab: viewModel.tabs[0].id) == Self.claude)
        #expect(resumes.take(project: fixture.projectRoot).isEmpty, "the marker's tabs were still taken once")
        viewModel.terminateAll()
    }

    @Test func aShellThatIsNeverReadyIsNotTypedIntoAndKeepsItsOffer() async throws {
        let sleeper = Sleeper()
        let viewModel = await restoredPanel(
            [Self.record(Self.claude)], resumes: resumes([(0, .claude)], sleeper: sleeper)
        )
        #expect(await Poll.until { sleeper.waits.count == pacing.readinessChecks })
        try await Task.sleep(for: .milliseconds(20)) // The last check's answer.
        #expect(sleeper.waits == [pacing.firstDelay, pacing.retryInterval, pacing.retryInterval])
        #expect(typed(viewModel) == [[]], "no output yet: never typed into")
        #expect(viewModel.resumeOffer(ofTab: viewModel.tabs[0].id) == Self.claude)
        viewModel.terminateAll()
    }

    @Test func aShellStillWaitingForItsFirstPromptMarkIsNotReady() {
        let ready = { (integration: ShellIntegrationStatus, output: Bool, secret: Bool) in
            TerminalTabsViewModel.isReadyForUpdateResume(
                isRunning: true, hasOutput: output, integration: integration, isAtSecretPrompt: secret
            )
        }
        #expect(ready(.active, true, false))
        #expect(ready(.off, true, false))
        #expect(!ready(.waiting, true, false))
        #expect(!ready(.active, false, false))
        #expect(!ready(.active, true, true))
        #expect(!TerminalTabsViewModel.isReadyForUpdateResume(
            isRunning: false, hasOutput: true, integration: .off, isAtSecretPrompt: false
        ))
    }

    @Test func aBusyShellIsCheckedAgainWithoutANotice() async throws {
        let sleeper = Sleeper()
        sleeper.beforeEach = {
            simulateOutputEverywhere()
            let busy = sleeper.waits.count == 1 // Something of the shell's own start runs at the first check.
            fixture.sessionProvider.sessions.first?.foregroundActivityResult =
                busy ? .running(processNames: ["direnv"]) : .idle
        }
        let viewModel = await restoredPanel(
            [Self.record(Self.claude)], resumes: resumes([(0, .claude)], sleeper: sleeper)
        )
        let session = try #require(fixture.session(of: viewModel.tabs.first))
        #expect(await Poll.until { session.typedLines.count == 1 })
        #expect(viewModel.aiSessionNotice == nil, "the update resume tries again instead of saying busy")
        #expect(sleeper.waits == [pacing.firstDelay, pacing.retryInterval])
        viewModel.terminateAll()
    }

    // MARK: Resume All

    @Test func resumeAllTypesEveryOfferedSession() async {
        let viewModel = await restoredPanel(
            [Self.record(Self.claude), Self.record(nil), Self.record(Self.codex)],
            resumes: UpdateRelaunchResumes(entries: [])
        )
        #expect(viewModel.canResumeAll)
        await viewModel.resumeAll()
        #expect(typed(viewModel) == [["claude --resume \(Self.id)"], [], ["codex resume \(Self.id)"]])
        #expect(!viewModel.canResumeAll, "no offer left")
        viewModel.terminateAll()
    }

    @Test func resumeAllIsDisabledWithoutOffers() async {
        let viewModel = await fixture.makeActivatedViewModel()
        #expect(!viewModel.canResumeAll)
        await viewModel.resumeAll()
        #expect(typed(viewModel) == [[]])
        viewModel.terminateAll()
    }
}

import CoreKit
import Foundation
@testable import Kite
import Testing

/// `.commandFailed` holds only an exit code: wherever it reaches the popup or a switch card, the user reads a sentence
/// about what failed, in English and in Vietnamese. Other errors keep their own description.
@MainActor
struct BranchFailureTextTests {
    private static let exitCode = GitError.commandFailed(exitCode: 128)
    private static let exitSentence = exitCode.errorDescription ?? ""
    private let target = BranchSwitchTarget(name: "other", action: .existing)
    private let created = BranchSwitchTarget(name: "new", action: .create)

    private func message(of phase: BranchSwitchPhase) -> String? {
        if case let .failed(_, failure, _) = phase {
            return failure.errorDescription
        }
        return nil
    }

    @Test(arguments: BranchGitStep.allCases, ["en", "vi"])
    func everyStepHasItsOwnSentence(step: BranchGitStep, language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let text = BranchPopupText.failure(Self.exitCode, during: step, bundle: bundle)
        #expect(!text.hasPrefix("git.failure"), "the key came back: the string is missing")
        #expect(!text.contains("128"))
        #expect(text != Self.exitSentence)
        let others = BranchGitStep.allCases.filter { $0 != step }
        #expect(others.allSatisfy { BranchPopupText.failure(Self.exitCode, during: $0, bundle: bundle) != text })
    }

    @Test func theSentencesSayWhatFailed() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        #expect(BranchPopupText.failure(Self.exitCode, during: .listing, bundle: english) == """
        Kite couldn’t read this repository’s branches. Check the repository in the terminal, then retry.
        """)
        #expect(BranchPopupText.failure(Self.exitCode, during: .stashing, bundle: english).contains("stash"))
    }

    @Test func aSignalIsMappedLikeAnExitCode() {
        let text = BranchPopupText.failure(.commandFailed(exitCode: -15), during: .switching)
        #expect(text == BranchPopupText.failure(Self.exitCode, during: .switching))
    }

    @Test(arguments: [GitError.notARepository, .branchNotFound(name: "main"), .switchFailedAfterStash])
    func otherErrorsKeepTheirDescription(error: GitError) {
        for step in BranchGitStep.allCases {
            #expect(BranchPopupText.failure(error, during: step) == error.errorDescription)
        }
    }

    @Test func listingBranchesShowsTheSentence() async {
        let fixture = await BranchPopupFixture(
            branches: [],
            status: GitStatusFactory.status(head: .branch(name: "main", oid: "1a2b3c4d5e6f"))
        )
        fixture.service.setBranches(.failure(Self.exitCode))
        await fixture.open()
        #expect(fixture.popup.loading == .failed(Self.exitCode))
        let vietnamese = Locale(identifier: "vi")
        let text = GitStepFailure(error: Self.exitCode, step: .listing).message(locale: vietnamese)
        #expect(text == BranchPopupText.failure(
            Self.exitCode, during: .listing, bundle: LocalizedBundle.bundle(for: vietnamese), locale: vietnamese
        ))
        #expect(text != BranchPopupText.failure(Self.exitCode, during: .listing))
    }

    @Test func aPlainSwitchShowsTheSentence() {
        var flow = BranchSwitchFlow()
        flow.apply(.start(target))
        flow.apply(.failed(Self.exitCode))
        #expect(message(of: flow.phase) == BranchPopupText.failure(Self.exitCode, during: .switching))
    }

    @Test func creatingABranchShowsTheSentence() {
        var flow = BranchSwitchFlow()
        flow.apply(.start(created))
        flow.apply(.failed(Self.exitCode))
        #expect(message(of: flow.phase) == BranchPopupText.failure(Self.exitCode, during: .creating))
        #expect(message(of: flow.phase) != Self.exitSentence)
    }

    @Test func stashingShowsTheSentence() {
        var flow = BranchSwitchFlow()
        flow.apply(.start(target))
        flow.apply(.failed(.wouldOverwrite(files: ["a.txt"])))
        flow.apply(.requestStash)
        flow.apply(.confirmStash)
        flow.apply(.failed(Self.exitCode))
        #expect(message(of: flow.phase) == BranchPopupText.failure(Self.exitCode, during: .stashing))
        #expect(message(of: flow.phase) != Self.exitSentence)
    }
}

import AppKit
@testable import Kite
import Testing

/// Brief 29B merge fix B: one card at a time, through the real view models in the real window. Every opener closes the
/// branch popup and cancels the discard card (nothing is discarded or stashed), and the reverse. While git runs, see
/// `RunningGitKeepsItsCardTests`.
@MainActor
@Suite(.serialized)
struct CardsCloseEachOtherTests: CardScenario {
    typealias Opener = CardOpener

    @Test(arguments: Opener.allCases)
    func everyOpenerClosesTheBranchPopup(opener: Opener) async throws {
        let hosted = try await hosted()
        await openPopup(in: hosted)
        open(opener, in: hosted)
        #expect(!hosted.workspace.branchPopup.isPresented)
        #expect(isUp(opener, in: hosted))
        await hosted.close()
    }

    @Test(arguments: Opener.allCases)
    func everyOpenerCancelsTheDiscardCardAndNothingIsDiscarded(opener: Opener) async throws {
        let hosted = try await hosted()
        await askDiscard(in: hosted)
        #expect(hosted.workspace.changes.discardRequest != nil)
        open(opener, in: hosted)
        #expect(hosted.workspace.changes.discardRequest == nil)
        #expect(isUp(opener, in: hosted))
        await expectNothingDiscarded(in: hosted)
        await hosted.close()
    }

    @Test(arguments: Opener.allCases)
    func everyOpenerCancelsTheAmendCardAndNothingIsAmended(opener: Opener) async throws {
        let hosted = try await hosted()
        let commit = hosted.workspace.commit
        commit.draft = "Mine"
        commit.toggleAmend()
        await commit.waitUntilIdle()
        #expect(commit.amendCard != nil)
        open(opener, in: hosted)
        #expect(commit.amendCard == nil)
        #expect(!commit.isAmending)
        #expect(commit.draft == "Mine")
        #expect(isUp(opener, in: hosted))
        await hosted.close()
    }

    @Test(arguments: Opener.allCases)
    func theAmendCardClosesEveryOtherCard(opener: Opener) async throws {
        let hosted = try await hosted()
        open(opener, in: hosted)
        hosted.workspace.commit.toggleAmend()
        await hosted.workspace.commit.waitUntilIdle()
        #expect(!isUp(opener, in: hosted))
        #expect(hosted.workspace.commit.amendCard != nil)
        hosted.workspace.commit.cancelAmend()
        await hosted.close()
    }

    @Test(arguments: Opener.allCases)
    func theBranchPopupClosesEveryOtherCard(opener: Opener) async throws {
        let hosted = try await hosted()
        open(opener, in: hosted)
        #expect(isUp(opener, in: hosted))
        hosted.workspace.toggleBranches()
        await hosted.workspace.branchPopup.loadTask?.value
        #expect(!isUp(opener, in: hosted))
        #expect(hosted.workspace.branchPopup.isPresented)
        await hosted.close()
    }

    @Test func theBranchPopupCancelsTheDiscardCard() async throws {
        let hosted = try await hosted()
        await askDiscard(in: hosted)
        hosted.workspace.toggleBranches()
        #expect(hosted.workspace.changes.discardRequest == nil)
        #expect(hosted.workspace.branchPopup.isPresented)
        await expectNothingDiscarded(in: hosted)
        await hosted.close()
    }

    @Test(arguments: Opener.allCases)
    func theDiscardCardClosesEveryOtherCard(opener: Opener) async throws {
        let hosted = try await hosted()
        open(opener, in: hosted)
        await askDiscard(in: hosted)
        #expect(!isUp(opener, in: hosted))
        #expect(hosted.workspace.changes.discardRequest != nil)
        hosted.workspace.changes.cancelDiscard()
        await hosted.close()
    }

    @Test func theDiscardCardClosesTheBranchPopup() async throws {
        let hosted = try await hosted()
        await openPopup(in: hosted)
        await askDiscard(in: hosted)
        #expect(!hosted.workspace.branchPopup.isPresented)
        #expect(hosted.workspace.changes.discardRequest != nil)
        hosted.workspace.changes.cancelDiscard()
        await hosted.close()
    }

    /// Esc on the question only steps back to the refused card; another card closes both, and nothing is stashed.
    @Test(arguments: Opener.allCases)
    func theStashQuestionClosesAndNothingIsStashed(opener: Opener) async throws {
        let hosted = try await hosted()
        await refuse(in: hosted)
        hosted.workspace.branchPopup.requestStash()
        open(opener, in: hosted)
        #expect(!hosted.workspace.branchPopup.isPresented)
        #expect(isUp(opener, in: hosted))
        let calls = hosted.tool.project.fixture.branches.calls
        #expect(!calls.contains {
            if case .stashAndSwitch = $0 {
                true
            } else {
                false
            }
        })
        await hosted.close()
    }

    /// Brief 33: a tool window's key moves the keyboard, so it closes every card first (the focus itself:
    /// `ToolWindowKeyOverCardTests`).
    @Test(arguments: Opener.allCases)
    func theTerminalKeyClosesEveryCard(opener: Opener) async throws {
        let hosted = try await hosted()
        open(opener, in: hosted)
        #expect(isUp(opener, in: hosted))
        hosted.workspace.toggleToolWindow(.terminal)
        #expect(!isUp(opener, in: hosted))
        await hosted.close()
    }

    @Test func theTerminalKeyClosesTheGitCardsAndNothingIsDiscardedOrAmended() async throws {
        let hosted = try await hosted()
        let commit = hosted.workspace.commit
        await openPopup(in: hosted)
        hosted.workspace.toggleToolWindow(.terminal)
        #expect(!hosted.workspace.branchPopup.isPresented)
        await askDiscard(in: hosted)
        #expect(hosted.workspace.changes.discardRequest != nil)
        hosted.workspace.toggleToolWindow(.terminal)
        #expect(hosted.workspace.changes.discardRequest == nil)
        await expectNothingDiscarded(in: hosted)
        commit.draft = "Mine"
        commit.toggleAmend()
        await commit.waitUntilIdle()
        #expect(commit.amendCard != nil)
        hosted.workspace.toggleToolWindow(.terminal)
        #expect(commit.amendCard == nil)
        #expect(!commit.isAmending)
        await hosted.close()
    }
}

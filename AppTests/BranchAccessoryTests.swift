import CoreKit
import Foundation
@testable import Kite
import Testing

/// The terminal strip's branch accessory (text, counts, accessibility label), read from explicit language tables
/// and locales (never the machine's).
struct BranchAccessoryTests {
    private typealias Factory = GitStatusFactory
    private let english = Locale(identifier: "en_US")
    private let vietnamese = Locale(identifier: "vi_VN")

    private func ready(_ status: GitRepositoryStatus) -> GitPanelState {
        .ready(GitStatusPresentation(status: status))
    }

    private func accessory(_ state: GitPanelState, language: String) throws -> BranchAccessory? {
        let bundle = try LocalizationBundle.bundle(for: language)
        return BranchAccessory(state: state, bundle: bundle, locale: language == "vi" ? vietnamese : english)
    }

    private func matches(_ accessory: BranchAccessory, head: String, counts: String?, label: String) -> Bool {
        accessory.head == head && accessory.counts == counts && accessory.accessibilityLabel == label
    }

    @Test func branchWithAheadBehind() throws {
        let state = ready(Factory.status(aheadBehind: GitAheadBehind(ahead: 2, behind: 1)))
        let en = try #require(try accessory(state, language: "en"))
        #expect(matches(
            en, head: "main", counts: "↑2 ↓1", label: "Branch main, 2 ahead, 1 behind"
        ))
        let vi = try #require(try accessory(state, language: "vi"))
        #expect(vi.head == "main")
        #expect(vi.counts == "↑2 ↓1")
        #expect(vi.accessibilityLabel == "Nhánh main, đi trước 2, đi sau 1")
    }

    @Test func largeCountsFollowTheLocale() throws {
        let state = ready(Factory.status(aheadBehind: GitAheadBehind(ahead: 1234, behind: 5678)))
        let en = try #require(try accessory(state, language: "en"))
        #expect(en.counts == "↑1,234 ↓5,678")
        #expect(en.accessibilityLabel == "Branch main, 1,234 ahead, 5,678 behind")
        let vi = try #require(try accessory(state, language: "vi"))
        #expect(vi.counts == "↑1.234 ↓5.678")
        #expect(vi.accessibilityLabel == "Nhánh main, đi trước 1.234, đi sau 5.678")
    }

    @Test func branchWithoutUpstreamHasNoCounts() throws {
        let en = try #require(try accessory(ready(Factory.status()), language: "en"))
        #expect(matches(en, head: "main", counts: nil, label: "Branch main"))
        let vi = try #require(try accessory(ready(Factory.status()), language: "vi"))
        #expect(vi.accessibilityLabel == "Nhánh main")
    }

    @Test func detachedHeadShowsTheShortID() throws {
        let state = ready(Factory.status(head: .detached(oid: "1a2b3c4d5e6f7a8b9c0d1a2b3c4d5e6f7a8b9c0d")))
        let en = try #require(try accessory(state, language: "en"))
        #expect(matches(
            en, head: "Detached at 1a2b3c4", counts: nil, label: "Detached at 1a2b3c4"
        ))
        let vi = try #require(try accessory(state, language: "vi"))
        #expect(vi.head == "Tách rời tại 1a2b3c4")
        #expect(vi.accessibilityLabel == "Tách rời tại 1a2b3c4")
    }

    @Test func detachedHeadWithCountsKeepsThem() throws {
        let state = ready(Factory.status(
            head: .detached(oid: "1a2b3c4d5e6f"),
            aheadBehind: GitAheadBehind(ahead: 0, behind: 3)
        ))
        let en = try #require(try accessory(state, language: "en"))
        #expect(en.counts == "↑0 ↓3")
        #expect(en.accessibilityLabel == "Detached at 1a2b3c4, 0 ahead, 3 behind")
    }

    @Test func unbornBranchSaysNoCommitsYet() throws {
        let state = ready(Factory.status(head: .unborn(name: "main")))
        let en = try #require(try accessory(state, language: "en"))
        #expect(matches(
            en, head: "main — No commits yet", counts: nil, label: "main — No commits yet"
        ))
        let vi = try #require(try accessory(state, language: "vi"))
        #expect(vi.head == "main — Chưa có commit nào")
    }

    @Test(arguments: [GitPanelState.notARepository, .waitingForEnvironment, .loading, .unavailable])
    func hiddenWithoutRepositoryData(state: GitPanelState) throws {
        #expect(try accessory(state, language: "en") == nil)
    }

    @Test func hiddenWhenGitReportsNoBranch() throws {
        let status = GitRepositoryStatus(
            root: Factory.root,
            status: GitStatus(branch: nil, changes: []),
            operation: .none
        )
        #expect(try accessory(ready(status), language: "en") == nil)
    }

    @Test func headDisplayKeepsTheParts() {
        #expect(GitHeadDisplay(head: .branch(name: "dev", oid: "abc")) == .branch(name: "dev"))
        #expect(GitHeadDisplay(head: .detached(oid: "0123456789")) == .detached(shortID: "0123456"))
        #expect(GitHeadDisplay(head: .unborn(name: "trunk")) == .unborn(name: "trunk"))
        #expect(GitHeadDisplay(head: nil) == .unknown)
    }
}

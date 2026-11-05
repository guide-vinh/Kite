import CoreKit
import Foundation
@testable import Kite
import Testing

/// The sidebar header's branch line in every git state the rules name (CLAUDE.md §5): a branch with and without an
/// upstream, detached HEAD, no commits yet, merge and rebase in progress, not a repository, and no status yet. Read
/// from explicit language tables and locales (never the machine's).
struct SidebarBranchLineTests {
    private typealias Factory = GitStatusFactory
    private let english = Locale(identifier: "en_US")
    private let vietnamese = Locale(identifier: "vi_VN")

    private func line(_ state: GitPanelState, language: String = "en") throws -> SidebarBranchLine? {
        let bundle = try LocalizationBundle.bundle(for: language)
        return SidebarBranchLine(state: state, bundle: bundle, locale: language == "vi" ? vietnamese : english)
    }

    private func ready(_ status: GitRepositoryStatus) -> GitPanelState {
        .ready(GitStatusPresentation(status: status))
    }

    @Test func branchWithUpstreamShowsTheNameAndTheCounts() throws {
        let state = ready(Factory.status(aheadBehind: GitAheadBehind(ahead: 2, behind: 1)))
        let en = try #require(try line(state))
        #expect(en.symbolName == SymbolName.branch)
        #expect(en.title == "main")
        #expect(en.isHead)
        #expect(en.counts == "↑2 ↓1")
        #expect(en.operation == nil)
        #expect(en.accessibilityLabel == "Branch main, 2 ahead, 1 behind")
        let vi = try #require(try line(state, language: "vi"))
        #expect(vi.accessibilityLabel == "Nhánh main, đi trước 2, đi sau 1")
    }

    @Test func branchWithoutUpstreamHasNoCounts() throws {
        let en = try #require(try line(ready(Factory.status())))
        #expect(en.title == "main")
        #expect(en.counts == nil)
        #expect(en.accessibilityLabel == "Branch main")
    }

    @Test func detachedHeadShowsTheShortIDWithItsOwnGlyph() throws {
        let state = ready(Factory.status(head: .detached(oid: "1a2b3c4d5e6f7a8b9c0d")))
        let en = try #require(try line(state))
        #expect(en.symbolName == SymbolName.detachedHead)
        #expect(en.title == "Detached at 1a2b3c4")
        #expect(en.isHead)
        #expect(try line(state, language: "vi")?.title == "Tách rời tại 1a2b3c4")
    }

    @Test func noCommitsYetSaysSo() throws {
        let state = ready(Factory.status(head: .unborn(name: "main")))
        let en = try #require(try line(state))
        #expect(en.symbolName == SymbolName.branch)
        #expect(en.title == "main — No commits yet")
        #expect(en.counts == nil)
        #expect(try line(state, language: "vi")?.title == "main — Chưa có commit nào")
    }

    @Test func mergeInProgressIsAppendedAndSpoken() throws {
        let state = ready(Factory.status(aheadBehind: GitAheadBehind(ahead: 0, behind: 3), operation: .merging))
        let en = try #require(try line(state))
        #expect(en.title == "main")
        #expect(en.counts == "↑0 ↓3")
        #expect(en.operation == "Merge in progress")
        #expect(en.accessibilityLabel == "Branch main, 0 ahead, 3 behind, Merge in progress")
        let vi = try #require(try line(state, language: "vi"))
        #expect(vi.operation == "Đang hợp nhất (merge)")
        #expect(vi.accessibilityLabel == "Nhánh main, đi trước 0, đi sau 3, Đang hợp nhất (merge)")
    }

    @Test func rebaseInProgressOnADetachedHead() throws {
        let state = ready(Factory.status(head: .detached(oid: "abcdef0123456"), operation: .rebasing))
        let en = try #require(try line(state))
        #expect(en.title == "Detached at abcdef0")
        #expect(en.operation == "Rebase in progress")
        #expect(en.accessibilityLabel == "Detached at abcdef0, Rebase in progress")
        #expect(try line(state, language: "vi")?.operation == "Đang rebase")
    }

    @Test func notARepositoryUsesTheFolderGlyphAndSecondaryText() throws {
        let en = try #require(try line(.notARepository))
        #expect(en.symbolName == SymbolName.branchLineNotARepository)
        #expect(en.title == "Not a git repository")
        #expect(!en.isHead)
        #expect(en.counts == nil)
        #expect(en.operation == nil)
        #expect(en.accessibilityLabel == "Not a git repository")
        #expect(try line(.notARepository, language: "vi")?.title == "Không phải kho git")
    }

    @Test(arguments: [GitPanelState.waitingForEnvironment, .loading, .unavailable])
    func emptyWhileTheStatusIsNotKnown(state: GitPanelState) throws {
        #expect(try line(state) == nil)
    }

    @Test func emptyWhenGitReportsNoBranch() throws {
        let status = GitRepositoryStatus(
            root: Factory.root,
            status: GitStatus(branch: nil, changes: []),
            operation: .none
        )
        #expect(try line(ready(status)) == nil)
    }

    /// Branch names with spaces or unicode are shown as they are.
    @Test func unicodeBranchNamesAreKept() throws {
        let state = ready(Factory.status(head: .branch(name: "tính năng/thanh bên", oid: "0123456")))
        #expect(try line(state)?.title == "tính năng/thanh bên")
    }
}

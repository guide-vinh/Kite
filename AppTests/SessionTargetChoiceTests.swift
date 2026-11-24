import CoreKit
import Foundation
@testable import Kite
import Testing

/// Which session "This session" shows, and why there is none (`SessionTargetChoice`, FR-GIT-23, FR-GIT-25).
struct SessionTargetChoiceTests {
    private typealias Tab = SessionTargetChoice.Tab
    private static let root = URL(filePath: "/repo", directoryHint: .isDirectory)
    private static let start = ContinuousClock.now

    private static func baseline(
        _ digit: Character, folder: URL = root, takenAfter seconds: Int = 0
    ) -> AISessionBaselineState {
        .ready(AISessionBaseline(
            tree: FakeGitSnapshotService.tree(digit), skippedLargeFiles: [], folder: folder,
            takenAfterStart: false, startedAt: start, takenAt: start + .seconds(seconds)
        ))
    }

    private static func tab(_ name: String, _ state: AISessionBaselineState?) -> Tab {
        Tab(id: UUID(), name: name, baseline: state)
    }

    @Test func theSelectedTabWithABaselineWins() {
        let older = Self.tab("one", Self.baseline("a", takenAfter: 1))
        let newer = Self.tab("two", Self.baseline("b", takenAfter: 2))
        let target = SessionTargetChoice.target(
            tabs: [older, newer],
            selectedTabID: older.id,
            repositoryRoot: Self.root
        )
        #expect(target?.tabID == older.id)
        #expect(target?.repositoryRoot == Self.root)
    }

    @Test func otherwiseTheNewestBaselineWins() {
        let plain = Self.tab("shell", nil)
        let newer = Self.tab("two", Self.baseline("b", takenAfter: 2))
        let older = Self.tab("one", Self.baseline("a", takenAfter: 1))
        let target = SessionTargetChoice.target(
            tabs: [plain, newer, older], selectedTabID: plain.id, repositoryRoot: Self.root
        )
        #expect(target?.tabID == newer.id)
    }

    /// A baseline in another repository, or no repository on the panel, is no target.
    @Test func aBaselineOutsideTheRepositoryIsNoTarget() {
        let outside = Self.tab(
            "x",
            Self.baseline("a", folder: URL(filePath: "/elsewhere", directoryHint: .isDirectory))
        )
        #expect(SessionTargetChoice.target(tabs: [outside], selectedTabID: nil, repositoryRoot: Self.root) == nil)
        let inside = Self.tab("y", Self.baseline("a", folder: Self.root.appending(path: "Sources")))
        #expect(SessionTargetChoice.target(tabs: [inside], selectedTabID: nil, repositoryRoot: Self.root) != nil)
        #expect(SessionTargetChoice.target(tabs: [inside], selectedTabID: nil, repositoryRoot: nil) == nil)
    }

    @Test func aSiblingFolderWithTheSamePrefixIsOutside() {
        let sibling = URL(filePath: "/repo-other", directoryHint: .isDirectory)
        #expect(!SessionTargetChoice.contains(Self.root, sibling))
        #expect(SessionTargetChoice.contains(Self.root, Self.root))
    }

    @Test func reasons() {
        let failed = Self.tab("a", .failed(.tooLarge))
        let pending = Self.tab("b", .pending)
        let plain = Self.tab("c", nil)
        #expect(SessionTargetChoice.unavailableReason(tabs: [plain], isRepository: true) == .noAISession)
        #expect(SessionTargetChoice.unavailableReason(tabs: [plain, pending], isRepository: true) == .pending)
        #expect(SessionTargetChoice.unavailableReason(tabs: [pending, failed], isRepository: true) == .tooLarge)
        #expect(SessionTargetChoice.unavailableReason(tabs: [plain], isRepository: false) == .notARepository)
        let notRepository = Self.tab("d", .failed(.notARepository))
        #expect(SessionTargetChoice.unavailableReason(tabs: [notRepository], isRepository: true) == .notARepository)
        let other = Self.tab("e", .failed(.failed(.snapshotStorageFailed)))
        #expect(SessionTargetChoice.unavailableReason(tabs: [other], isRepository: true) == .failed)
    }

    @Test func otherLiveSessionsInTheSameRepositoryAreNamed() throws {
        let mine = Self.tab("mine", Self.baseline("a", takenAfter: 2))
        let other = Self.tab("other", Self.baseline("b", takenAfter: 1))
        let outside = Self.tab("outside", Self.baseline("c", folder: URL(filePath: "/elsewhere")))
        let pending = Self.tab("pending", .pending)
        let tabs = [mine, other, outside, pending]
        let target = try #require(SessionTargetChoice.target(
            tabs: tabs,
            selectedTabID: mine.id,
            repositoryRoot: Self.root
        ))
        #expect(SessionTargetChoice.otherSessions(tabs: tabs, target: target) == ["other"])
    }

    @Test(arguments: [
        (SessionChangesUnavailableReason.notARepository, "The AI session’s folder is not a git repository."),
        (.tooLarge, "No session baseline: too many or too large untracked files."),
        (.failed, "The session baseline could not be taken."),
        (.pending, "The session baseline is still being taken."),
        (.noAISession, "No AI session in this project."),
    ])
    func reasonsReadInBothLanguages(reason: SessionChangesUnavailableReason, english: String) throws {
        let en = try LocalizationBundle.bundle(for: "en")
        let vi = try LocalizationBundle.bundle(for: "vi")
        #expect(reason.text(bundle: en, locale: Locale(identifier: "en")) == english)
        let vietnamese = reason.text(bundle: vi, locale: Locale(identifier: "vi"))
        #expect(!vietnamese.isEmpty && vietnamese != english && !vietnamese.hasPrefix("git."))
    }

    @Test func noticesReadInBothLanguages() throws {
        let en = try LocalizationBundle.bundle(for: "en")
        let vi = try LocalizationBundle.bundle(for: "vi")
        let english = Locale(identifier: "en")
        let vietnamese = Locale(identifier: "vi")
        #expect(SessionChangesNotice.largeFilesSkipped(3).text(bundle: en, locale: english)
            == "Large files not included: 3")
        #expect(SessionChangesNotice.largeFilesSkipped(3).text(bundle: vi, locale: vietnamese) == "Không gồm 3 tệp lớn")
        #expect(SessionChangesNotice.otherSession(name: "kite").text(bundle: en, locale: english)
            == "May include changes from another session (kite)")
        #expect(SessionChangesNotice.otherSession(name: "kite").text(bundle: vi, locale: vietnamese)
            == "Có thể gồm thay đổi của phiên khác (kite)")
        #expect(SessionChangesNotice.takenAfterStart.text(bundle: en, locale: english)
            == "May include the agent’s first edits")
        #expect(SessionChangesNotice.takenAfterStart.text(bundle: vi, locale: vietnamese)
            == "Có thể gồm các sửa đổi đầu tiên của agent")
    }
}

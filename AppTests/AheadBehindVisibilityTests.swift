import CoreKit
import Foundation
@testable import Kite
import Testing

/// The branch line shows only the counts that need action (step 41b): ahead only "↑1", behind only "↓2", both
/// "↑1 ↓2", in sync no counts at all; the spoken label and tooltip say the same. Read from explicit language tables
/// and locales (never the machine's).
struct AheadBehindVisibilityTests {
    private typealias Factory = GitStatusFactory
    private let english = Locale(identifier: "en_US")
    private let vietnamese = Locale(identifier: "vi_VN")

    private func line(_ ahead: Int, _ behind: Int, language: String) throws -> SidebarBranchLine? {
        let bundle = try LocalizationBundle.bundle(for: language)
        let state = GitPanelState.ready(GitStatusPresentation(
            status: Factory.status(aheadBehind: GitAheadBehind(ahead: ahead, behind: behind))
        ))
        return SidebarBranchLine(state: state, bundle: bundle, locale: language == "vi" ? vietnamese : english)
    }

    @Test func aheadOnlyShowsTheUpArrow() throws {
        let en = try #require(try line(1, 0, language: "en"))
        #expect(en.counts == "↑1")
        #expect(en.accessibilityLabel == "Branch main, 1 ahead")
        let vi = try #require(try line(1, 0, language: "vi"))
        #expect(vi.counts == "↑1")
        #expect(vi.accessibilityLabel == "Nhánh main, đi trước 1")
    }

    @Test func behindOnlyShowsTheDownArrow() throws {
        let en = try #require(try line(0, 2, language: "en"))
        #expect(en.counts == "↓2")
        #expect(en.accessibilityLabel == "Branch main, 2 behind")
        let vi = try #require(try line(0, 2, language: "vi"))
        #expect(vi.counts == "↓2")
        #expect(vi.accessibilityLabel == "Nhánh main, đi sau 2")
    }

    @Test func bothShowBothArrows() throws {
        let en = try #require(try line(1, 2, language: "en"))
        #expect(en.counts == "↑1 ↓2")
        #expect(en.accessibilityLabel == "Branch main, 1 ahead, 2 behind")
        let vi = try #require(try line(1, 2, language: "vi"))
        #expect(vi.counts == "↑1 ↓2")
        #expect(vi.accessibilityLabel == "Nhánh main, đi trước 1, đi sau 2")
    }

    /// In sync with the upstream: nothing drawn, and the label is the same as without an upstream.
    @Test func inSyncShowsNoCounts() throws {
        let en = try #require(try line(0, 0, language: "en"))
        #expect(en.counts == nil)
        #expect(en.accessibilityLabel == "Branch main")
        let vi = try #require(try line(0, 0, language: "vi"))
        #expect(vi.counts == nil)
        #expect(vi.accessibilityLabel == "Nhánh main")
    }

    @Test func singleCountsFollowTheLocale() throws {
        let en = try #require(try line(1234, 0, language: "en"))
        #expect(en.counts == "↑1,234")
        #expect(en.accessibilityLabel == "Branch main, 1,234 ahead")
        let vi = try #require(try line(0, 5678, language: "vi"))
        #expect(vi.counts == "↓5.678")
        #expect(vi.accessibilityLabel == "Nhánh main, đi sau 5.678")
    }

    @Test func textIsNilWhenInSync() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let inSync: String? = AheadBehindText.text(GitAheadBehind(ahead: 0, behind: 0), bundle: bundle, locale: english)
        #expect(inSync == nil)
        let behind: String? = AheadBehindText.text(GitAheadBehind(ahead: 0, behind: 7), bundle: bundle, locale: english)
        #expect(behind == "↓7")
    }
}

import AppKit
@testable import Kite
import Testing

/// The Changes section header in the real window: in Vietnamese at a large size at the scaled minimum sidebar width
/// the section's name stays as wide as it is with room to spare (it read "Untrac…" before). With the scaled minimum
/// (brief 30 G1) the link keeps its words there too.
@MainActor
struct GitSectionHeaderFitTests {
    private func probe(size: UITextSize, sidebarWidth: Double?, locale: String) async throws -> GitSectionHeaderProbe {
        let probe = GitSectionHeaderProbe()
        var options = BranchSnapshotWindow.Options(size: size, appearance: .aqua)
        options.sidebarTab = .changes
        options.status = .success(GitChangesSample.all)
        options.sidebarWidth = sidebarWidth
        options.localeIdentifier = locale
        options.sectionHeaderProbe = probe
        let window = try #require(await BranchSnapshotWindow(options))
        _ = await Poll.until { !probe.titleWidths.isEmpty }
        window.window.contentView?.layoutSubtreeIfNeeded()
        await window.close()
        return probe
    }

    @Test func theNameStaysWholeAndTheLinkGivesWay() async throws {
        let wide = try await probe(size: .large, sidebarWidth: Layout.sidebarMaxWidth, locale: "vi")
        let narrow = try await probe(
            size: .large, sidebarWidth: Layout.sidebarMinimumWidth(at: UITextSize.large.scale), locale: "vi"
        )
        #expect(wide.glyphLinks.isEmpty)
        #expect(narrow.glyphLinks.isEmpty, "the scaled minimum leaves the link its words")
        let whole = try #require(wide.titleWidths[.untracked])
        #expect(narrow.titleWidths[.untracked] == whole)
    }

    @Test func atMediumTheLinkKeepsItsWords() async throws {
        let probe = try await probe(size: .medium, sidebarWidth: nil, locale: "en")
        #expect(probe.glyphLinks.isEmpty)
    }
}

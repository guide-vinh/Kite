import AppKit
@testable import Kite
import Testing

/// The Changes section header in the real window: in Vietnamese at Extra Large with the narrow sidebar the link gives
/// way, and the section's name stays as wide as it is with room to spare (it read "Untrac…" before).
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
        let wide = try await probe(size: .extraLarge, sidebarWidth: Layout.sidebarMaxWidth, locale: "vi")
        let narrow = try await probe(size: .extraLarge, sidebarWidth: Layout.sidebarMinWidth, locale: "vi")
        #expect(wide.glyphLinks.isEmpty)
        #expect(narrow.glyphLinks.contains(.untracked))
        let whole = try #require(wide.titleWidths[.untracked])
        #expect(narrow.titleWidths[.untracked] == whole)
    }

    @Test func atMediumTheLinkKeepsItsWords() async throws {
        let probe = try await probe(size: .medium, sidebarWidth: nil, locale: "en")
        #expect(probe.glyphLinks.isEmpty)
    }
}

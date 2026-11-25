import Foundation
@testable import Kite
import Testing

/// G9: handoff file names (`HubHandoffFileName`): UTC time first (they sort by when they were written, whatever the
/// user's calendar or time zone), then a plain ASCII slug of the project, `-n` for later attempts.
struct HubHandoffFileNameTests {
    private static let created = Date(timeIntervalSince1970: 1_795_000_000) // 2026-11-18T11:06:40Z.

    @Test func timeThenSlug() {
        #expect(HubHandoffFileName.name(created: Self.created, project: "harbor", attempt: 1)
            == "20261118T110640Z-harbor.md")
        #expect(HubHandoffFileName.name(created: Self.created, project: "harbor", attempt: 2)
            == "20261118T110640Z-harbor-2.md")
    }

    @Test(arguments: [
        ("My Project", "my-project"),
        ("Dự án Đẹp", "du-an-dep"),
        ("say \"hi\" 'there'", "say-hi-there"),
        ("  --a..b__c--  ", "a-b-c"),
        ("日本語", HubHandoffFileName.fallbackSlug),
        ("", HubHandoffFileName.fallbackSlug),
        ("line\nbreak\ttab", "line-break-tab"),
    ])
    func slugs(project: String, slug: String) {
        #expect(HubHandoffFileName.slug(project) == slug)
    }

    @Test func aLongNameIsCutWithoutATrailingDash() {
        let name = String(repeating: "a", count: Limits.hubHandoffSlugLength - 1) + " tail"
        let slug = HubHandoffFileName.slug(name)
        #expect(slug.count <= Limits.hubHandoffSlugLength)
        #expect(!slug.hasSuffix("-"))
    }

    @Test func namesSortByTime() {
        let earlier = HubHandoffFileName.name(created: Self.created, project: "zebra", attempt: 1)
        let later = HubHandoffFileName.name(created: Self.created.addingTimeInterval(1), project: "apple", attempt: 1)
        #expect(earlier < later)
    }

    @Test func theFolderIsHandoffsInTheHub() {
        let hub = URL(filePath: "/tmp/Kite Hub", directoryHint: .isDirectory)
        #expect(HubHandoffFileName.folder(in: hub).lastPathComponent == "handoffs")
    }
}

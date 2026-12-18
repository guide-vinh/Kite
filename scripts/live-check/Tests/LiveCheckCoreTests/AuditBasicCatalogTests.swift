import LiveCheckCore
import Testing

/// AUDITBASIC: the five background checks of the basic everyday features come last in the catalog, automated; AB.disk
/// and AB.term have their own time limits.
struct AuditBasicCatalogTests {
    static let ids = ["AB.editor", "AB.disk", "AB.git", "AB.term", "AB.close"]
    static let withManualParts = ["AB.editor"]
    /// The checks with their own time limit, set in the catalog (the others use `Timing.checkTimeout`).
    static let ownTimeout: Set<String> = ["AB.disk", "AB.term"]

    let catalog = CheckCatalog()

    @Test func theChecksComeLastAndAreAutomated() throws {
        #expect(Array(catalog.ids.dropLast(IdleWindowTests.ids.count + SplitTests.ids.count + 1)
                .suffix(Self.ids.count)) == Self.ids)
        for id in Self.ids {
            let check = try #require(catalog.check(id: id))
            #expect(check.requirement == .automated, "\(id)")
            #expect((check.timeout != Timing.checkTimeout) == Self.ownTimeout.contains(id), "\(id)")
        }
    }
}

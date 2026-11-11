import LiveCheckCore
import Testing

struct CheckCatalogTests {
    let catalog = CheckCatalog()
    let letters = (UnicodeScalar("A").value ... UnicodeScalar("Z").value).compactMap { UnicodeScalar($0) }
        .map { String(Character($0)) }
    let v1 = ["V1.soak", "V1.replay", "V1.claude", "V1.switch8", "V1.restore", "V1.perf"]

    @Test func hasEveryIdInRunOrder() {
        #expect(catalog.ids == v1 + letters + ["42.7", "42.8"])
        #expect(catalog.ids.count == 34)
    }

    @Test func idsAreUniqueAndTextsNonEmpty() {
        #expect(Set(catalog.ids).count == catalog.ids.count)
        for check in catalog.checks {
            #expect(!check.title.trimmingCharacters(in: .whitespaces).isEmpty, "\(check.id) title")
            #expect(!check.expected.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "\(check.id) expected")
            #expect(!check.expected.contains("\n"), "\(check.id) expected text is one paragraph")
        }
    }

    @Test func usesTheHarnessFixtureNamesNotTheUsersOnes() {
        let all = catalog.checks.map(\.expected).joined(separator: " ")
        for old in ["dong-bo", "di-truoc", "mau-editor", "hinh.png", "mo-ngoai", "pbcopy"] {
            #expect(!all.contains(old), "\(old) still in the catalog")
        }
        for name in ["in-sync", "ahead", "editor-sample", "stripes.png", "open-later/one", "third", "kite-stand-in"] {
            #expect(all.contains(name), "\(name) missing from the catalog")
        }
    }

    @Test func everythingIsAutomatedForNowWithNamedPersonParts() {
        for check in catalog.checks {
            #expect(check.requirement == .automated, "\(check.id)")
        }
        let withManualParts = catalog.checks.filter { !$0.manualParts.isEmpty }.map(\.id)
        #expect(withManualParts == ["V1.switch8", "I", "R"])
    }

    @Test func replayNeedsAPersonOnlyWithoutRecordings() throws {
        let replay = try #require(catalog.check(id: "V1.replay"))
        #expect(replay.prerequisite?.relativePath == "recordings/claude/scrubbed")
        guard case let .needsPerson(reason) = replay.effectiveRequirement(prerequisiteExists: { _ in false }) else {
            Issue.record("expected needsPerson")
            return
        }
        #expect(reason.contains("make run-termrec"))
        #expect(replay.effectiveRequirement(prerequisiteExists: { _ in true }) == .automated)
        let soak = try #require(catalog.check(id: "V1.soak"))
        #expect(soak.effectiveRequirement(prerequisiteExists: { _ in false }) == .automated)
    }

    @Test func soakHasALongBoundedTimeoutAndOthersTheDefault() throws {
        let soak = try #require(catalog.check(id: "V1.soak"))
        #expect(soak.timeout == Timing.soakTimeout)
        #expect(Timing.soakTimeout > Timing.soakDuration)
        #expect(catalog.checks.filter { !$0.id.hasPrefix("V1.") }.allSatisfy { $0.timeout == Timing.checkTimeout })
        let v1 = Dictionary(uniqueKeysWithValues: catalog.checks.map { ($0.id, $0.timeout) })
        #expect(v1["V1.replay"] == Timing.replayTimeout && v1["V1.claude"] == Timing.claudeCheckTimeout)
        #expect(v1["V1.switch8"] == Timing.switchCheckTimeout && v1["V1.perf"] == Timing.perfCheckTimeout)
        #expect(v1["V1.restore"] == Timing.checkTimeout)
    }

    @Test func selectionKeepsCatalogOrderAndReportsUnknownIds() {
        let result = catalog.selection(["Z", "A", "nope", "42.8"])
        #expect(result.checks.map(\.id) == ["A", "Z", "42.8"])
        #expect(result.unknown == ["nope"])
    }
}

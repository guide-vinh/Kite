import LiveCheckCore
import Testing

struct CheckCatalogTests {
    let catalog = CheckCatalog()
    let letters = (UnicodeScalar("A").value ... UnicodeScalar("Z").value).compactMap { UnicodeScalar($0) }
        .map { String(Character($0)) }.filter { $0 != "G" } // G left with the engine switch (TE-MIG-05)
    let v1 = ["V1.soak", "V1.replay", "V1.claude", "V1.switch8", "V1.restore", "V1.perf", "V1.updater"]
    let lcTwoAI = [
        "L2.ai.stub", "L2.ai.icon", "L2.ai.rows", "L2.ai.keys", "L2.ai.facts", "L2.ai.inactive", "L2.sec.prompt",
        "L2.hub.default", "L2.hub.notice", "L2.ai.codexPill",
    ]
    let lc2Terminal = L2CatalogTests.ids

    @Test func hasEveryIdInRunOrder() {
        let step43 = (1 ... 9).map { "43.\($0)" }
        #expect(catalog.ids == v1 + letters + ["42.7", "42.8"] + step43 + lcTwoAI + lc2Terminal + TermTabTests.ids
            + DragTabsTests.ids + ["AU.trust"] + LiveFreeTests.ids + UpdateRelaunchTests.ids
            + AuditBasicCatalogTests.ids + IdleWindowTests.ids + SplitTests.ids + ["A3.script"])
        #expect(catalog.ids.count == 53 + lc2Terminal.count + TermTabTests.ids.count + DragTabsTests.ids.count + 1
            + LiveFreeTests.ids.count + UpdateRelaunchTests.ids.count + AuditBasicCatalogTests.ids.count
            + IdleWindowTests.ids.count + SplitTests.ids.count + 1)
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
        let notAutomated = ["L2.ai.facts", "L2.ai.inactive", "L2.hub.default", "L2.hub.notice"]
        for check in catalog.checks where !notAutomated.contains(check.id) {
            #expect(check.requirement == .automated, "\(check.id)")
        }
        let withManualParts = catalog.checks.filter { !$0.manualParts.isEmpty }.map(\.id)
        #expect(withManualParts == [
            "V1.switch8", "B", "E", "H", "I", "K", "M", "Q", "R", "S", "U", "W", "Z",
            "43.1", "43.2", "43.6", "43.7", "43.8", "43.9", "L2.ai.icon", "L2.ai.rows", "L2.ai.keys",
        ] + L2CatalogTests.withManualParts + TermTabTests.withManualParts + DragTabsTests.withManualParts
            + LiveFreeTests.withManualParts + AuditBasicCatalogTests.withManualParts + IdleWindowTests.withManualParts
            + SplitTests.withManualParts)
    }

    /// Brief LC1-p6: the person-only parts named by Peers 3, 4 and 5 are in the catalog.
    @Test func personOnlyPartsAreInTheCatalog() throws {
        func parts(_ id: String) throws -> String {
            try #require(catalog.check(id: id)).manualParts.joined(separator: " ")
        }
        #expect(try parts("H").contains("OpenKey"))
        #expect(try parts("I").contains("no sound") && parts("I").contains("flash"))
        #expect(try parts("M").contains("badge") && parts("B").contains("bottom border"))
        #expect(try parts("Q").contains("trackpad") && parts("R").contains("Dock"))
        #expect(try parts("E").contains("↑1") && parts("K").contains("cut") && parts("S").contains("frame"))
        #expect(try parts("U").contains("dots") && parts("W").contains("hover") && parts("Z").contains("fits"))
        #expect(try parts("V1.switch8").contains("flicker"))
        #expect(try parts("43.1").contains("⎿") && parts("43.2").contains("frontmost"))
        #expect(try parts("43.6").contains("chevron") && parts("43.7").contains("quotes"))
        #expect(try parts("43.8").contains("card"))
        #expect(try parts("43.9").contains("switcher"))
        let automatic = ["A", "C", "D", "F", "J", "L", "N", "O", "P", "T", "V", "X", "Y", "42.7", "42.8"]
        #expect(try parts("L2.ai.icon").contains("template images") && parts("L2.ai.rows").contains("chip"))
        #expect(try parts("L2.ai.keys").contains("hover plate"))
        for id in automatic + ["43.3", "43.4", "43.5", "L2.ai.stub", "L2.sec.prompt", "L2.ai.codexPill"] {
            #expect(try parts(id).isEmpty, "\(id) has no person-only part")
        }
    }

    /// A manual part does not turn an observed pass into "needs a person": it is shown next to the outcome.
    @Test func manualPartsKeepTheObservedOutcome() throws {
        let check = try #require(catalog.check(id: "M"))
        let line = ResultLine(
            id: check.id, title: check.title, outcome: .pass("badge seen"), screenshotPath: nil,
            manualParts: check.manualParts
        )
        #expect(line.outcome.status == "PASS")
        #expect(line.text.hasPrefix("PASS | M |"))
        #expect(line.reasonText.contains("needs a person: the bell badge's place"))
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
        #expect(catalog.checks
            .filter {
                !$0.id.hasPrefix("V1.") && !AuditBasicCatalogTests.ownTimeout.contains($0.id) && $0.id != "A3.script"
            }
            .allSatisfy { $0.timeout == Timing.checkTimeout })
        let v1 = Dictionary(uniqueKeysWithValues: catalog.checks.map { ($0.id, $0.timeout) })
        #expect(v1["V1.replay"] == Timing.replayTimeout && v1["V1.claude"] == Timing.claudeCheckTimeout)
        #expect(v1["V1.switch8"] == Timing.switchCheckTimeout && v1["V1.perf"] == Timing.perfCheckTimeout)
        #expect(v1["V1.restore"] == Timing.checkTimeout)
        #expect(v1["V1.updater"] == Timing.updaterCheckTimeout && Timing.updaterCheckTimeout > Timing
            .updaterLaunchQuiet)
    }

    @Test func selectionKeepsCatalogOrderAndReportsUnknownIds() {
        let result = catalog.selection(["Z", "A", "nope", "42.8"])
        #expect(result.checks.map(\.id) == ["A", "Z", "42.8"])
        #expect(result.unknown == ["nope"])
    }
}

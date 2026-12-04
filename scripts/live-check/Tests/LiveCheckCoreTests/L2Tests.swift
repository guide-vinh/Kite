import CoreGraphics
import Foundation
import LiveCheckCore
import Testing

/// The LC2 terminal / single-file / Run checks' catalog entries (brief LC2-p2).
struct L2CatalogTests {
    static let ids = [
        "L2.term.pill", "L2.term.keys",
        "L2.sfo.inProject", "L2.sfo.outside", "L2.sfo.noWindow", "L2.sfo.several", "L2.sfo.unreadable", "L2.sfo.panel",
        "L2.sfo.reveal", "L2.sfo.cold",
        "L2.run.tasks", "L2.run.problems", "L2.run.open",
    ]
    static let withManualParts = ["L2.term.pill", "L2.sfo.inProject", "L2.sfo.noWindow", "L2.run.problems"]

    let catalog = CheckCatalog()

    @Test func theLC2TerminalChecksComeLastBeforeTermTab() {
        let later = TermTabTests.ids.count + DragTabsTests.ids.count + 1 + LiveFreeTests.ids.count
            + UpdateRelaunchTests.ids.count + AuditBasicCatalogTests.ids.count + IdleWindowTests.ids.count
            + SplitTests.ids.count + 1 // + A3.script
        #expect(Array(catalog.ids.dropLast(later).suffix(Self.ids.count)) == Self.ids)
        for id in Self.ids {
            let check = catalog.check(id: id)
            #expect(check?.requirement == .automated, "\(id)")
            #expect(check?.timeout == Timing.checkTimeout, "\(id)")
        }
    }

    @Test func manualPartsNameWhatOnlyAPersonCanDo() throws {
        func parts(_ id: String) throws -> String {
            try #require(catalog.check(id: id)).manualParts.joined(separator: " ")
        }
        #expect(try parts("L2.sfo.inProject").contains("Dock"))
        #expect(try parts("L2.sfo.noWindow").contains("home folder"))
        #expect(try parts("L2.term.pill").contains("drawing"))
        #expect(try parts("L2.run.problems").contains("colours"))
        for id in Self.ids where !Self.withManualParts.contains(id) {
            #expect(try parts(id).isEmpty, "\(id)")
        }
    }

    @Test func expectedTextsQuoteTheAppsLabels() throws {
        let pill = try #require(catalog.check(id: "L2.term.pill")).expected
        #expect(pill.contains(L2Labels.newOutputTitle) && pill.contains(L2Labels.newOutputHelp.prefix(20)))
        let keys = try #require(catalog.check(id: "L2.term.keys")).expected
        for title in [L2Labels.scrollPageUp, L2Labels.scrollPageDown, L2Labels.scrollToTop, L2Labels.scrollToBottom] {
            #expect(keys.contains(title), "\(title)")
        }
        let panel = try #require(catalog.check(id: "L2.sfo.panel")).expected
        #expect(panel.contains(L2Labels.openFileItem) && panel.contains(L2Labels.openFileMessage))
        let problems = try #require(catalog.check(id: "L2.run.problems")).expected
        #expect(problems.contains(L2Labels.unresolvedMissing))
    }
}

struct L2ScrollViewTests {
    static func text(_ rows: [String]) -> String {
        rows.joined(separator: "\n")
    }

    let bottom = L2ScrollView(
        text: text(["L2K-0396", "L2K-0397", "L2K-0398", "L2K-0399", "L2K-0400", "% "]),
        prefix: "L2K-"
    )

    @Test func readsTheNumberOfEachRow() {
        #expect(bottom.rows == 6 && bottom.topNumber == 396)
        #expect(bottom.shownNumbers == [396, 397, 398, 399, 400] && bottom.shows(400))
        #expect(bottom.numbers.last == .some(nil))
        #expect(bottom.summary == "rows 6, top 396, shown 396…400")
    }

    @Test func onlyWholeNumberedLinesCount() {
        let view = L2ScrollView(
            text: Self.text(["% seq -f 'L2K-%04g' 1 400", "  L2K-0007  ", "L2K-12x", "xL2K-0001", ""]),
            prefix: "L2K-"
        )
        #expect(view.numbers == [nil, 7, nil, nil, nil])
    }

    @Test func aPageIsOneScreenLessOneLine() {
        #expect(bottom.pageLines == 5)
        let up = L2ScrollView(text: Self.text((391 ... 396).map { "L2K-0\($0)" }), prefix: "L2K-")
        #expect(bottom.isOnePage(below: up))
        let twoLines = L2ScrollView(text: Self.text((394 ... 399).map { "L2K-0\($0)" }), prefix: "L2K-")
        #expect(!bottom.isOnePage(below: twoLines))
        let fewerRows = L2ScrollView(text: Self.text((391 ... 395).map { "L2K-0\($0)" }), prefix: "L2K-")
        #expect(!bottom.isOnePage(below: fewerRows))
        #expect(L2ScrollView(text: "L2K-0001", prefix: "L2K-").pageLines == 1)
    }

    @Test func theTopHasTheFirstLineBelowOlderRows() {
        let top = L2ScrollView(text: Self.text(["% seq", "L2K-0001", "L2K-0002"]), prefix: "L2K-")
        #expect(top.isAtTop(first: 1))
        let cut = L2ScrollView(text: Self.text(["L2K-0001", "L2K-0002"]), prefix: "L2K-")
        #expect(!cut.isAtTop(first: 1))
        let middle = L2ScrollView(text: Self.text(["% seq", "L2K-0005"]), prefix: "L2K-")
        #expect(!middle.isAtTop(first: 1))
        #expect(!L2ScrollView(text: "% ", prefix: "L2K-").isAtTop(first: 1))
    }
}

struct L2PositionAndPlaceTests {
    @Test func offsetsBecomeOneBasedLinesAndColumns() {
        let text = "let a = 1\nlet b = 2\nlet c = 3\n"
        #expect(L2TextPosition(offset: 0, in: text) == L2TextPosition(line: 1, column: 1))
        #expect(L2TextPosition(offset: 24, in: text) == L2TextPosition(line: 3, column: 5))
        #expect(L2TextPosition(offset: 10, in: text)?.description == "2:1")
        #expect(L2TextPosition(offset: text.utf16.count, in: text) == L2TextPosition(line: 4, column: 1))
        #expect(L2TextPosition(offset: 99, in: text) == nil && L2TextPosition(offset: -1, in: text) == nil)
    }

    @Test func theFixtureProblemsPointIntoTheSourceText() {
        let lines = L2Fixtures.sourceText.components(separatedBy: "\n")
        for problem in L2Fixtures.problems where problem.path == L2Fixtures.sourceFile {
            #expect(lines[problem.line - 1].count >= problem.column, "\(problem.printed)")
        }
    }

    @Test func thePillSitsAtTheBottomCentre() {
        let terminal = CGRect(x: 100, y: 200, width: 600, height: 400)
        #expect(L2Place.isBottomCentre(CGRect(x: 350, y: 560, width: 100, height: 24), in: terminal))
        #expect(!L2Place.isBottomCentre(CGRect(x: 350, y: 220, width: 100, height: 24), in: terminal))
        #expect(!L2Place.isBottomCentre(CGRect(x: 120, y: 560, width: 100, height: 24), in: terminal))
        #expect(!L2Place.isBottomCentre(CGRect(x: 350, y: 590, width: 100, height: 24), in: terminal))
        #expect(!L2Place.isBottomCentre(nil, in: terminal) && !L2Place.isBottomCentre(terminal, in: nil))
    }
}

struct L2FixtureAndLabelTests {
    @Test func theScriptOnlyPrintsTheProblemsAndExitsOne() {
        let lines = L2Fixtures.scriptText.components(separatedBy: "\n").filter { !$0.isEmpty }
        #expect(lines.first == "#!/bin/sh" && lines.last == "exit 1")
        #expect(lines.dropFirst().dropLast().allSatisfy { $0.hasPrefix("printf '%s\\n' '") && $0.hasSuffix("'") })
        #expect(lines.count == L2Fixtures.problems.count + 2)
        for problem in L2Fixtures.problems {
            #expect(!problem.printed.contains("'"), "no quote inside a single-quoted word")
        }
        #expect(L2Fixtures.problems[0].printed == "Sources/Main.swift:3:5: error: use of unknown name missingName")
        #expect(L2Fixtures.errorCount == 1 && L2Fixtures.warningCount == 2)
    }

    @Test func theMakefileHasOneDescribedRuleWithATabRecipe() {
        #expect(L2Fixtures.makefileText == "check: ## Print sample compiler lines\n\t@sh tools/diagnostics.sh\n")
    }

    @Test func thePagerFileIsNumberedForTheViewReader() {
        let view = L2ScrollView(text: L2Fixtures.pagerText, prefix: L2Fixtures.pagerPrefix)
        #expect(view.shownNumbers == Array(1 ... Limits.l2PagerLines))
        #expect(L2Fixtures.pagerFile.hasPrefix(L2Fixtures.root + "/"))
        #expect(L2Labels.summaryWhileRunning(task: "check") == "check — Running…")
    }

    @Test func composedLabelsFollowTheAppsFormats() {
        #expect(L2Labels.summary(task: "check", state: L2Labels.failed(exit: 2), counts: L2Labels.counts(
            errors: 1, warnings: 2
        )) == "check — Failed (exit 2) · Errors: 1, warnings: 2")
        #expect(L2Labels.problemLabel(severity: "Error", file: "Main.swift", line: 3, column: 5, message: "m")
            == "Error, Main.swift 3:5, m")
        #expect(L2Labels.runAction(task: "check") == "Run “check” in a new terminal tab")
        #expect(L2Labels.windowTitle(file: "a.txt", project: "notes") == "a.txt — notes")
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        #expect(L2Labels.displayPath(home + "/x/locked.txt") == "~/x/locked.txt")
        #expect(L2Labels.unreadable(shownPath: "~/x/locked.txt") == "The file “~/x/locked.txt” could not be read.")
        #expect(L2Labels.unreadable(shownPath: "p").contains(L2Labels.readFailure))
    }
}

struct L2EvidenceTests {
    @Test func readoutsSitNextToTheScreenshots() {
        #expect(EvidenceNaming.readoutName(checkID: "L2.term.pill", index: 1) == "L2.term.pill-ax.txt")
        #expect(EvidenceNaming.readoutName(checkID: "L2.term.pill", index: 3) == "L2.term.pill-ax-3.txt")
        #expect(EvidenceNaming.readoutName(checkID: "a/b c", index: 1) == "a_b_c-ax.txt")
    }

    @Test func theRunWritesTheLC2FolderUnlessARoundIsGiven() throws {
        let parser = CommandLineParser(catalog: CheckCatalog())
        let base = ["run", "--app", "/a/Kite.app", "--lock-owner", "o"]
        #expect(try parser.parse(base).round == "LC2")
        #expect(try parser.parse(base + ["--round", "LC1"]).round == "LC1")
        #expect(EvidenceRound.current == "LC2")
        for bad in ["", "../x", "LC 2", "a/b", String(repeating: "x", count: EvidenceRound.maxLength + 1), "LĆ2"] {
            #expect(throws: UsageError.self) { try EvidenceRound.validated(bad) }
        }
        #expect(throws: UsageError.self) { try parser.parse(["dry-run", "--app", "a", "--round", "LC1"]) }
    }

    @Test func theFunctionFlagIsItsOwnModifierAndNotShown() {
        let stroke = KeyStroke(.pageUp, [.command, .function])
        #expect(stroke.modifiers.contains(.function) && !KeyModifiers.command.contains(.function))
        #expect(stroke.modifiers.symbols == "⌘")
    }
}

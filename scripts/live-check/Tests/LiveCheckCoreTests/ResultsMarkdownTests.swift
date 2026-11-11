import LiveCheckCore
import Testing

/// Brief LC1-p6 item 6: results.md sections, screenshot paths, exit status and focus takes.
struct ResultsMarkdownTests {
    func summary() -> RunSummary {
        var summary = RunSummary()
        summary.record(ResultLine(
            id: "M", title: "Bell on the rail", outcome: .pass("badge"), screenshotPath: "/e/M-2.png",
            manualParts: ["the badge's place"]
        ))
        summary.record(ResultLine(id: "C", title: "New AI Session", outcome: .fail("no tab"), screenshotPath: nil))
        summary.record(ResultLine(
            id: "U",
            title: "Show whitespace",
            outcome: .needsPerson("no screenshots"),
            screenshotPath: nil
        ))
        summary.record(ResultLine(
            id: "V1.replay", title: "Recordings", outcome: .notRun("no implementation yet"), screenshotPath: nil
        ))
        summary.recordFreshRelaunch(after: "C")
        summary.focusTakes = 2
        return summary
    }

    func section(_ text: String, from start: String, to end: String) -> String {
        guard let from = text.range(of: start), let until = text.range(
            of: end,
            range: from.upperBound ..< text.endIndex
        )
        else { return "" }
        return String(text[from.upperBound ..< until.lowerBound])
    }

    @Test func sectionsHoldTheirChecks() {
        let text = ResultsMarkdown.render(summary(), header: ["app: A.app"], screenshots: [:])
        let ran = section(text, from: ResultsMarkdown.ranHeading, to: ResultsMarkdown.personHeading)
        #expect(ran.contains("**M**") && ran.contains("**C**") && !ran.contains("**U**"))
        let whole = section(text, from: ResultsMarkdown.wholeChecksHeading, to: ResultsMarkdown.manualPartsHeading)
        #expect(whole.contains("**U**") && !whole.contains("**M**"))
        let manual = section(text, from: ResultsMarkdown.manualPartsHeading, to: ResultsMarkdown.notRunHeading)
        #expect(manual.contains("- **M** Bell on the rail (PASS): the badge's place"))
        let notRun = section(text, from: ResultsMarkdown.notRunHeading, to: "PASS 1")
        #expect(notRun.contains("**V1.replay**") && !notRun.contains("**C**"))
    }

    @Test func headerHasExitStatusFocusTakesAndFreshRelaunches() {
        let text = ResultsMarkdown.render(summary(), header: ["app: A.app"], screenshots: [:])
        #expect(text
            .hasPrefix(ResultsMarkdown.title + "\n\n- app: A.app\n- exit status: 1 (at least one check failed)"))
        #expect(text.contains("- focus takes: 2\n- fresh relaunches: after C"))
        #expect(text.hasSuffix("PASS 1, FAIL 1, PERSON 1, NOT RUN 1; focus takes 2; exit 1\n"))
        let final = ResultsMarkdown.render(summary(), header: [], screenshots: [:], exitStatus: .aborted)
        #expect(final.contains("- exit status: 2 (the run was aborted)") && final.hasSuffix("exit 2\n"))
    }

    @Test func everyScreenshotIsListedAndEmptySectionsSayNone() {
        let text = ResultsMarkdown.render(summary(), header: [], screenshots: ["M": ["/e/M.png", "/e/M-2.png"]])
        #expect(text.contains("  - screenshots: `/e/M.png`, `/e/M-2.png`"))
        let empty = ResultsMarkdown.render(RunSummary(), header: [], screenshots: [:])
        #expect(empty.components(separatedBy: ResultsMarkdown.none + "\n").count - 1 == 5)
        #expect(empty.contains("- focus takes: 0\n- fresh relaunches: none"))
    }
}

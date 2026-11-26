import LiveCheckCore
import Testing

struct RunSummaryTests {
    func line(_ outcome: CheckOutcome, id: String = "A") -> ResultLine {
        ResultLine(id: id, title: "Title", outcome: outcome, screenshotPath: nil)
    }

    @Test func emptyRunSucceeds() {
        #expect(RunSummary().exitStatus == .success)
        #expect(RunSummary().exitStatus.rawValue == 0)
    }

    @Test func passNotRunAndPersonSucceed() {
        var summary = RunSummary()
        summary.record(line(.pass("ok")))
        summary.record(line(.notRun("no implementation yet")))
        summary.record(line(.needsPerson("sound")))
        #expect(summary.exitStatus == .success)
    }

    @Test func anyFailExitsOne() {
        var summary = RunSummary()
        summary.record(line(.pass("ok")))
        summary.record(line(.fail("focus lost")))
        #expect(summary.exitStatus == .checkFailed)
        #expect(summary.exitStatus.rawValue == 1)
    }

    @Test func abortWinsOverFailAndKeepsTheFirstReason() {
        var summary = RunSummary()
        summary.record(line(.fail("x")))
        summary.abort("focus lost 3 times")
        summary.abort("later")
        #expect(summary.exitStatus == .aborted)
        #expect(summary.exitStatus.rawValue == 2)
        #expect(summary.abortReason == "focus lost 3 times")
        #expect(summary.footer.contains("ABORTED: focus lost 3 times"))
    }

    @Test func setupErrorIsThree() {
        #expect(RunExitStatus.setupError.rawValue == 3)
    }

    @Test func countsPerStatus() {
        var summary = RunSummary()
        summary.record(line(.pass("a")))
        summary.record(line(.notRun("b")))
        summary.record(line(.notRun("c")))
        #expect(summary.counts == "PASS 1, FAIL 0, PERSON 0, NOT RUN 2")
    }
}

struct ResultLineTests {
    @Test func oneLineWithAllFields() {
        let line = ResultLine(
            id: "C", title: "New AI Session", outcome: .fail("tab printed\nnothing"),
            screenshotPath: "/e/C.png", manualParts: ["sound"]
        )
        #expect(line.text == "FAIL | C | New AI Session | tab printed nothing; needs a person: sound | /e/C.png")
        #expect(!line.markdown.contains("\n"))
        #expect(line.markdown.hasPrefix("- [ ] **C** New AI Session: FAIL"))
    }

    @Test func noScreenshotIsADash() {
        let line = ResultLine(id: "A", title: "T", outcome: .noImplementation, screenshotPath: nil)
        #expect(line.text == "NOT RUN | A | T | no implementation yet | -")
        #expect(line.markdown.hasPrefix("- [-]"))
    }

    @Test func noImplementationTextIsHonest() {
        #expect(CheckOutcome.noImplementation == .notRun("no implementation yet"))
    }
}

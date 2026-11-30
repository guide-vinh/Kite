import CoreGraphics
import Foundation
import LiveCheckCore
import Testing

@Suite("Terminal geometry")
struct TerminalGeometryTests {
    private let viewport = CGRect(x: 100, y: 0, width: 240, height: 24)

    @Test func pillsAreWholeOrHiddenNeverCut() {
        let whole = CGRect(x: 100, y: 0, width: 120, height: 24)
        let second = CGRect(x: 220.5, y: 0, width: 120, height: 24)
        let hidden = CGRect(x: 342, y: 0, width: 120, height: 24)
        let cut = CGRect(x: 280, y: 0, width: 120, height: 24)
        #expect(TerminalGeometry.cutPills([whole, second, hidden], viewport: viewport).isEmpty)
        #expect(TerminalGeometry.wholeCount([whole, second, hidden], viewport: viewport) == 2)
        #expect(TerminalGeometry.cutPills([whole, cut], viewport: viewport) == [1])
        #expect(TerminalGeometry.isOutside(CGRect(x: -20, y: 0, width: 120, height: 24), of: viewport))
    }

    @Test func boxEndsRightBelowItsRow() {
        // LC2 run B: table (648,472 624×29), text row (660,478 600×16): one 28 pt row and its divider.
        let table = CGRect(x: 648, y: 472, width: 624, height: 29)
        let row = CGRect(x: 660, y: 478, width: 600, height: 16)
        #expect(TerminalGeometry.endsRightBelow(box: table, row: row, slack: 4))
        #expect(TerminalGeometry.endsRightBelow(box: CGRect(x: 0, y: 212, width: 10, height: 18), row: CGRect(
            x: 0, y: 212, width: 10, height: 16
        ), slack: 4))
        #expect(!TerminalGeometry.endsRightBelow(
            box: CGRect(x: 648, y: 472, width: 624, height: 320),
            row: row,
            slack: 4
        ))
        #expect(!TerminalGeometry.endsRightBelow(
            box: CGRect(x: 648, y: 472, width: 624, height: 15),
            row: row,
            slack: 4
        ))
        #expect(!TerminalGeometry.endsRightBelow(
            box: CGRect(x: 648, y: 472, width: 624, height: 45),
            row: row,
            slack: 4
        ))
    }

    @Test func overflowAndSameFrames() {
        #expect(TerminalGeometry.overflows(contentMaxY: 900, viewportMaxY: 500))
        #expect(!TerminalGeometry.overflows(contentMaxY: 500.5, viewportMaxY: 500))
        let frame = CGRect(x: 10, y: 20, width: 300, height: 200)
        #expect(TerminalGeometry.same(frame, frame.offsetBy(dx: 1, dy: -1)))
        #expect(!TerminalGeometry.same(frame, frame.insetBy(dx: 0, dy: 3)))
    }

    @Test func orderAndCoverage() {
        let restore = CGRect(x: 300, y: 0, width: 24, height: 24)
        #expect(TerminalGeometry.isAfter(CGRect(x: 326, y: 0, width: 24, height: 24), restore))
        #expect(!TerminalGeometry.isAfter(CGRect(x: 270, y: 0, width: 24, height: 24), restore))
        let window = CGRect(x: 0, y: 0, width: 1000, height: 800)
        #expect(TerminalGeometry.covers(CGRect(x: 8, y: 36, width: 984, height: 756), window, fraction: 0.8))
        #expect(!TerminalGeometry.covers(CGRect(x: 300, y: 400, width: 700, height: 400), window, fraction: 0.8))
        #expect(!TerminalGeometry.covers(window, .zero, fraction: 0.8))
    }

    @Test func dividerStopsAtTheMainMinimum() {
        let stopped = TerminalGeometry.dividerStoppedAtMinimum(
            bottomHeight: 760, mainHeight: 150, oldMaximum: 600, mainMinimum: 144, slack: 16
        )
        let capped = TerminalGeometry.dividerStoppedAtMinimum(
            bottomHeight: 600, mainHeight: 310, oldMaximum: 600, mainMinimum: 144, slack: 16
        )
        let tooFar = TerminalGeometry.dividerStoppedAtMinimum(
            bottomHeight: 900, mainHeight: 100, oldMaximum: 600, mainMinimum: 144, slack: 16
        )
        #expect(stopped && !capped && !tooFar)
    }

    @Test func rowsGroupFramesByTopEdge() {
        let rows = TerminalGeometry.rows([
            CGRect(x: 10, y: 100, width: 200, height: 20), CGRect(x: 300, y: 100.5, width: 60, height: 20),
            CGRect(x: 10, y: 121, width: 200, height: 20), .zero,
        ])
        #expect(rows.count == 2)
        #expect(rows.first?.maxX == 360)
    }
}

@Suite("Terminal texts, prefs and verdict")
struct TerminalTextTests {
    @Test func titlesNameTheProject() {
        #expect(ProjectWindowTitle.shows("ahead", project: "ahead"))
        #expect(ProjectWindowTitle.shows("README.md — ahead", project: "ahead"))
        #expect(!ProjectWindowTitle.shows("README.md — in-sync", project: "ahead"))
        #expect(!ProjectWindowTitle.shows(nil, project: "ahead"))
    }

    @Test func aboutVersionAndMenuOrder() {
        #expect(TerminalText.aboutShowsVersion(["KiteAgentCheck", "Version 1.0.0 (7)"], version: "1.0.0", build: "7"))
        #expect(!TerminalText.aboutShowsVersion(["Version 0.1.0 (2)"], version: "1.0.0", build: "7"))
        let file = ["Open Folder…", "Open Recent", "New Terminal Tab", "New AI Session", "Save"]
        #expect(TerminalText.follows("New AI Session", "New Terminal Tab", in: file))
        #expect(!TerminalText.follows("New Terminal Tab", "New AI Session", in: file))
        #expect(!TerminalText.follows("New AI Session", "Save", in: file))
    }

    @Test func typedLinesMustAllBeExact() {
        let good = String(repeating: "git push\n", count: 10)
        #expect(TerminalText.wrongLines(in: good, expected: "git push", count: 10).isEmpty)
        #expect(TerminalText.wrongLines(
            in: good.replacingOccurrences(of: "\n", with: "\r\n"),
            expected: "git push",
            count: 10
        ).isEmpty)
        let bad = "git push\ngit puâh\n" + String(repeating: "git push\n", count: 7)
        #expect(TerminalText.wrongLines(in: bad, expected: "git push", count: 10) == ["git puâh", "(missing line 10)"])
        #expect(TerminalText.wrongLines(in: good + "git pushgit push\n", expected: "git push", count: 10)
            == ["(extra line) git pushgit push"])
    }

    @Test func pillBellAndNotice() {
        #expect(TerminalText.pillHasMark(["Running, zsh, Bell rang", nil]))
        #expect(!TerminalText.pillNeedsYou(["Running, zsh, Bell rang", nil]))
        #expect(!TerminalText.pillHasMark(["Running, zsh", nil]))
        let notice = "“kite-no-such-tool” was not found in your login shell. Install it, or change the command."
        #expect(TerminalText.noticeNames("kite-no-such-tool", in: ["Dismiss", notice]))
        #expect(!TerminalText.noticeNames("kite-no-such-tool", in: ["Checking for “kite-no-such-tool”…"]))
    }

    @Test func prefsDecodeJSONData() throws {
        let plist: [String: Any] = [
            "terminal.fontSize": Data("14.5".utf8), "terminal.aiSessionCommand": Data("\"\\/bin\\/tool\"".utf8),
            "projects.openTarget": Data("\"newWindow\"".utf8),
        ]
        let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        let prefs = TerminalPrefs(exported: data)
        #expect(prefs.number("terminal.fontSize") == 14.5)
        #expect(prefs.string("terminal.aiSessionCommand") == "/bin/tool")
        #expect(prefs.string(TerminalLabels.openTargetKey) == "newWindow")
        #expect(prefs.codeFontSizes(defaultTerminal: 12.5) == (editor: 14.5, terminal: 14.5))
        #expect(TerminalPrefs(exported: Data()).values.isEmpty)
        #expect(TerminalPrefs(values: [:]).codeFontSizes(defaultTerminal: 12.5) == (editor: 12.5, terminal: 12.5))
    }

    @Test func verdictNeverPassesWithPersonPartsOrFailures() {
        var verdict = TerminalVerdict()
        verdict.require(true, "a", seen: "1")
        #expect(verdict.outcome == .pass("a (1)"))
        verdict.person("telex")
        guard case let .needsPerson(text) = verdict.outcome else {
            Issue.record("expected needsPerson")
            return
        }
        #expect(text.contains("a (1)") && text.contains("telex"))
        verdict.require(false, "b", seen: "2")
        #expect(verdict.outcome.isFailure && verdict.hasFailed)
    }

    @Test func overflowLabelsArePlural() {
        #expect(TerminalLabels.overflowLabel(hidden: 1) == "1 more tab")
        #expect(TerminalLabels.overflowLabel(hidden: 4) == "4 more tabs")
        #expect(TerminalLabels.bellJump(project: "ahead") == "Terminal bell in ahead")
        #expect(TerminalLabels.aboutItem(appName: "KiteAgentCheck") == "About KiteAgentCheck")
    }
}

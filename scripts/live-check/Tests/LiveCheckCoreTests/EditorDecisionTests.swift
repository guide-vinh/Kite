import CoreGraphics
import Foundation
import LiveCheckCore
import Testing

struct EditorDecisionTests {
    @Test func verdictFailsOnAnyFailedFact() {
        var verdict = EditorVerdict()
        let first = verdict.expect(true, "a")
        let second = verdict.expect(false, "b")
        #expect(first && !second)
        verdict.needsPerson("drawing")
        #expect(verdict.outcome == .fail("not as expected: b | checked: a"))
    }

    @Test func verdictNamesPersonPartsAndNeverPassesEmpty() {
        var verdict = EditorVerdict()
        #expect(verdict.outcome == .fail("nothing was checked"))
        verdict.expect(true, "menu checked")
        #expect(verdict.outcome == .pass("checked: menu checked"))
        verdict.needsPerson("dots are faint")
        #expect(verdict.outcome == .needsPerson("checked: menu checked | needs a person: dots are faint"))
    }

    @Test func branchLabelsWithoutZeroCounts() {
        #expect(!EditorBranchLabel.showsZeroCount("main"))
        #expect(EditorBranchLabel.ahead("main") == nil)
        #expect(EditorBranchLabel.branch("main") == "main")
        #expect(!EditorBranchLabel.showsZeroCount("main, 1 ahead"))
        #expect(EditorBranchLabel.ahead("main, 1 ahead") == 1)
        #expect(EditorBranchLabel.behind("main, 1 ahead") == nil)
        #expect(EditorBranchLabel.branch("main, 1 ahead") == "main")
        // Today's label (BranchAccessory): "Branch main, 1 ahead".
        #expect(EditorBranchLabel.branch("Branch main, 1 ahead") == EditorBranchLabel.spokenBranch("main"))
        #expect(EditorBranchLabel.ahead("Branch main, 1 ahead") == 1)
        #expect(EditorBranchLabel.ahead(EditorBranchLabel.spokenBranch("main")) == nil)
        #expect(EditorBranchLabel.ahead("main, 10 ahead, 2 behind") == 10)
        #expect(EditorBranchLabel.behind("main, 10 ahead, 2 behind") == 2)
    }

    @Test func branchLabelsWithZeroCounts() {
        #expect(EditorBranchLabel.showsZeroCount("main ↑0 ↓0"))
        #expect(EditorBranchLabel.showsZeroCount("main ↑1 ↓0"))
        #expect(EditorBranchLabel.showsZeroCount("main, 0 ahead, 0 behind"))
        #expect(EditorBranchLabel.showsZeroCount("main, 1 ahead, 0 behind"))
        #expect(!EditorBranchLabel.showsZeroCount("main, 10 ahead"))
        #expect(EditorBranchLabel.ahead("main ↑1") == 1)
    }

    @Test func frameContainmentAllowsRounding() {
        let outer = CGRect(x: 100, y: 100, width: 300, height: 200)
        #expect(EditorGeometry.contains(outer, CGRect(x: 99.5, y: 100, width: 301, height: 50)))
        #expect(!EditorGeometry.contains(outer, CGRect(x: 120, y: 100, width: 300, height: 20)))
        #expect(!EditorGeometry.contains(outer, CGRect(x: 120, y: 90, width: 20, height: 20)))
    }

    @Test func hiddenWrappedAndGutterDecisions() {
        #expect(EditorGeometry.isHidden(CGRect(x: 10, y: 10, width: 0, height: 16)))
        #expect(EditorGeometry.isHidden(CGRect(x: 10, y: 10, width: 200, height: 0)))
        #expect(!EditorGeometry.isHidden(CGRect(x: 10, y: 10, width: 200, height: 16)))
        #expect(EditorGeometry.isWrapped(CGRect(x: 0, y: 0, width: 300, height: 48), singleLineHeight: 16))
        #expect(!EditorGeometry.isWrapped(CGRect(x: 0, y: 0, width: 900, height: 16), singleLineHeight: 16))
        #expect(!EditorGeometry.isWrapped(CGRect(x: 0, y: 0, width: 900, height: 16), singleLineHeight: 0))
        #expect(EditorGeometry.isRight(of: 50, CGRect(x: 50.5, y: 0, width: 10, height: 10)))
        #expect(!EditorGeometry.isRight(of: 50, CGRect(x: 40, y: 0, width: 10, height: 10)))
        let point = EditorGeometry.foldMarkerPoint(
            gutter: CGRect(x: 0, y: 0, width: 40, height: 500), line: CGRect(x: 44, y: 100, width: 200, height: 16)
        )
        #expect(point == CGPoint(x: 40 - EditorLimits.foldMarkerInset, y: 108))
        #expect(EditorGeometry.describe(CGRect(x: 1.4, y: 2.6, width: 300, height: 16)) == "x 1 y 3 w 300 h 16")
    }

    @Test func menuKeysOfBothKeymaps() {
        let commandS = EditorMenuKey.stroke(character: "S", modifiers: 0)
        #expect(commandS == KeyStroke(.s, [.command]))
        #expect(EditorMenuKey.stroke(character: "G", modifiers: 1 << 2 | 1 << 3) == KeyStroke(.g, [.control]))
        #expect(EditorMenuKey.stroke(character: "e", modifiers: 1 << 1) == KeyStroke(.e, [.option, .command]))
        #expect(EditorMenuKey.stroke(character: "-", modifiers: 1 << 0) == KeyStroke(.minus, [.shift, .command]))
        #expect(EditorMenuKey.stroke(character: "=", modifiers: 1 << 0) == KeyStroke(.equal, [.shift, .command]))
        let left = EditorMenuKey.stroke(character: "\u{F702}", modifiers: 1 << 0 | 1 << 1)
        #expect(left == KeyStroke(.leftArrow, [.shift, .option, .command]))
        #expect(EditorMenuKey.stroke(character: "V", modifiers: 1) == KeyStroke(.v, [.shift, .command]))
        #expect(EditorMenuKey.stroke(character: nil, modifiers: 0) == nil)
        #expect(EditorMenuKey.stroke(character: "é", modifiers: 0) == nil)
        #expect(EditorMenuKey.stroke(character: "ab", modifiers: 0) == nil)
    }

    @Test func imageInfoAndZoomText() {
        #expect(EditorImageText.showsPixelSize("640 × 400 pixels, 2 KB", width: 640, height: 400))
        #expect(!EditorImageText.showsPixelSize("400 × 640 pixels, 2 KB", width: 640, height: 400))
        #expect(EditorImageText.percent("53%") == 53)
        #expect(EditorImageText.percent("150 %") == 150)
        #expect(EditorImageText.percent("1,250%") == 1250)
        #expect(EditorImageText.percent("1:1") == nil)
        #expect(EditorImageText.percent("%") == nil)
        #expect(EditorImageText.percent("abc%") == nil)
    }
}

import AppKit
@testable import EditorKit
import Foundation
import Testing

/// Opt-in (`KITE_PERF_TESTS=1`, as `EditorPerformanceTests`): typing with 50 carets spread over a 10k-line file.
/// Budget [design choice]: per keystroke median < 60 ms, max < 120 ms in a Debug build. Each caret costs about one
/// storage edit (line index, layout invalidation); measured 2026-11-11 (Debug, Apple Silicon): median 35–46 ms
/// (most of it the line index moving every later line once per caret, which a Debug build does slowly). One
/// grouped storage edit (`beginEditing`) was measured slower (~128 ms: it invalidates everything between the first and
/// the last caret), so the carets are edited one by one inside one undo step.
@MainActor
struct MultiCaretPerformanceTests {
    static let caretCount = 50
    static let keystrokes = 100
    static let keystrokeMedianBudget = Duration.milliseconds(60)
    static let keystrokeMaxBudget = Duration.milliseconds(120)

    @Test(.enabled(if: EditorPerformanceTests.isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func typingAtFiftyCaretsInATenThousandLineFileStaysResponsive() {
        let lineCount = EditorPerformanceTests.typingLineCount
        let harness = EditorHarness(text: EditorPerformanceTests.swiftText(lines: lineCount))
        defer { harness.close() }
        let step = lineCount / Self.caretCount
        let carets = (0 ..< Self.caretCount).map { Caret(at: harness.buffer.lineIndex.lineStart($0 * step)) }
        harness.textView.setCarets(CaretSet(carets, primary: Self.caretCount / 2))
        harness.controller.scrollView.display()
        let clock = ContinuousClock()
        var durations: [Duration] = []
        for _ in 0 ..< Self.keystrokes {
            durations.append(clock.measure {
                harness.type("x")
                harness.controller.scrollView.displayIfNeeded()
            })
        }
        let sorted = durations.sorted()
        #expect(harness.textView.multiCarets?.count == Self.caretCount)
        #expect(harness.buffer.lineCount == lineCount)
        let typed = (harness.buffer.text as NSString).components(separatedBy: String(
            repeating: "x",
            count: Self.keystrokes
        ))
        #expect(typed.count == Self.caretCount + 1, "every caret typed every keystroke")
        #expect(sorted[sorted.count / 2] < Self.keystrokeMedianBudget)
        #expect(sorted[sorted.count - 1] < Self.keystrokeMaxBudget)
        print(
            "PERF editor keystroke at \(Self.caretCount) carets in 10k lines: \(EditorPerformanceTests.summary(durations))"
        )
    }
}

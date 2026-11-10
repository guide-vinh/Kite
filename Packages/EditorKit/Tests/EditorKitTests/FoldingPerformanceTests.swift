import AppKit
@testable import EditorKit
import Foundation
import Testing

/// Opt-in folding performance checks (`KITE_PERF_TESTS=1`, as `EditorPerformanceTests`) in a 10k-line Swift file:
/// finding the regions, folding and unfolding one region, Fold All and Unfold All (each with the redraw), and typing
/// with every region folded. Budgets (Lead's design choice for step 44, Debug build): one region < 50 ms, Fold All /
/// Unfold All < 500 ms, typing median < 16 ms as `EditorPerformanceTests`.
@MainActor
struct FoldingPerformanceTests {
    static let runs = 3
    static let lineCount = 10000
    static let keystrokes = 100
    static let regionBudget = Duration.milliseconds(50)
    static let allBudget = Duration.milliseconds(500)
    static let keystrokeMedianBudget = Duration.milliseconds(16)

    private static func harness() -> EditorHarness {
        let harness = EditorHarness(text: EditorPerformanceTests.swiftText(lines: lineCount))
        harness.controller.scrollView.display()
        return harness
    }

    private static func measure(_ body: () -> Void) -> Duration {
        ContinuousClock().measure(body)
    }

    @Test(.enabled(if: EditorPerformanceTests.isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func foldingOneRegionAndAllRegionsStaysWithinBudget() {
        var find: [Duration] = []
        var one: [Duration] = []
        var all: [Duration] = []
        var none: [Duration] = []
        for _ in 0 ..< Self.runs {
            let harness = Self.harness()
            let scrollView = harness.controller.scrollView
            find.append(Self.measure { _ = harness.controller.foldRegions }) // Cold: Fold All's worst case adds it.
            let middle = harness.controller.foldRegions[harness.controller.foldRegions.count / 2].line
            one.append(Self.measure {
                harness.controller.toggleFold(atLine: middle)
                scrollView.display()
                harness.controller.toggleFold(atLine: middle)
                scrollView.display()
            })
            all.append(Self.measure {
                harness.buffer.performFold(.foldAll)
                scrollView.display()
            })
            #expect(harness.buffer.folds.folds.count == harness.controller.foldRegions.count)
            none.append(Self.measure {
                harness.buffer.performFold(.unfoldAll)
                scrollView.display()
            })
            harness.close()
        }
        print("PERF folding find regions (10k lines): \(EditorPerformanceTests.summary(find))")
        print("PERF folding fold+unfold one region: \(EditorPerformanceTests.summary(one))")
        print("PERF folding Fold All: \(EditorPerformanceTests.summary(all))")
        print("PERF folding Unfold All: \(EditorPerformanceTests.summary(none))")
        #expect(one.allSatisfy { $0 < Self.regionBudget * 2 }) // Fold and unfold: two operations.
        #expect(zip(find, all).allSatisfy { $0 + $1 < Self.allBudget }) // A cold Fold All finds the regions first.
        #expect(none.allSatisfy { $0 < Self.allBudget })
    }

    @Test(.enabled(if: EditorPerformanceTests.isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func typingWithEveryRegionFoldedStaysResponsive() {
        let harness = Self.harness()
        defer { harness.close() }
        harness.buffer.performFold(.foldAll)
        let folds = harness.buffer.folds.folds.count
        harness.textView.setSelectedRange(NSRange(location: 0, length: 0))
        harness.controller.scrollView.display()
        var durations: [Duration] = []
        for _ in 0 ..< Self.keystrokes {
            durations.append(Self.measure {
                harness.type("x")
                harness.controller.scrollView.displayIfNeeded()
            })
        }
        let sorted = durations.sorted()
        #expect(folds > 1000)
        #expect(harness.buffer.folds.folds.count == folds) // Typed above every fold: they moved, none opened.
        #expect(sorted[sorted.count / 2] < Self.keystrokeMedianBudget)
        print("PERF folding keystroke with all folded: \(EditorPerformanceTests.summary(durations))")
    }
}

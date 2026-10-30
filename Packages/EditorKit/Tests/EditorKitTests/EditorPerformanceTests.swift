import AppKit
@testable import EditorKit
import Foundation
import Testing

/// Opt-in editor performance checks (`make perf-editor`): open a ~1 MB Swift file, type in a 10k-line file.
/// Budgets: open < 200 ms (charter); per keystroke median < 16 ms, max < 50 ms (Lead's design choice).
@MainActor
struct EditorPerformanceTests {
    nonisolated static let isEnabled = ProcessInfo.processInfo.environment["KITE_PERF_TESTS"] != nil
    static let runs = 3
    static let openTargetBytes = 1_000_000
    static let typingLineCount = 10000
    static let keystrokes = 200
    static let openBudget = Duration.milliseconds(200)
    static let keystrokeMedianBudget = Duration.milliseconds(16)
    static let keystrokeMaxBudget = Duration.milliseconds(50)

    private static let template = [
        "/// Documentation for item %d.",
        "@MainActor public final class Item%d: Sendable {",
        "    let name = \"item \\(%d) 👋\" // trailing comment",
        "    func compute(_ value: Double) -> Double { value * 1.5e3 + 0x%d }",
        "    /* block",
        "       comment %d */",
        "    var values: [Int] = [1, 2, 3, %d]",
        "}",
    ]

    static func swiftText(lines: Int) -> String {
        (0 ..< lines).map { index in
            template[index % template.count].replacingOccurrences(of: "%d", with: String(index))
        }.joined(separator: "\n")
    }

    static func swiftText(bytes: Int) -> String {
        var lines = 1000
        while swiftText(lines: lines).utf8.count < bytes {
            lines += 1000
        }
        return swiftText(lines: lines)
    }

    static func summary(_ durations: [Duration]) -> String {
        let sorted = durations.sorted()
        return "min \(sorted[0]) median \(sorted[sorted.count / 2]) max \(sorted[sorted.count - 1])"
    }

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func opensAMegabyteSwiftFileWithinBudget() {
        let text = Self.swiftText(bytes: Self.openTargetBytes)
        let clock = ContinuousClock()
        var durations: [Duration] = []
        for _ in 0 ..< Self.runs {
            var harness: EditorHarness?
            let duration = clock.measure {
                let opened = EditorHarness(text: text)
                opened.controller.scrollView.display()
                harness = opened
            }
            #expect(harness?.color(at: 0) == harness?.expected(.comment))
            #expect((harness?.controller.highlighter.lexedLineCount ?? 0) < 1000)
            harness?.close()
            durations.append(duration)
            #expect(duration < Self.openBudget, "open took \(duration)")
        }
        print("PERF editor open \(text.utf8.count) bytes: \(Self.summary(durations))")
    }

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func typingInATenThousandLineFileStaysResponsive() {
        let harness = EditorHarness(text: Self.swiftText(lines: Self.typingLineCount))
        defer { harness.close() }
        let middle = harness.buffer.lineIndex.lineStart(Self.typingLineCount / 2)
        harness.textView.setSelectedRange(NSRange(location: middle, length: 0))
        harness.textView.scrollRangeToVisible(NSRange(location: middle, length: 0))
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
        #expect(harness.buffer.changeCount == Self.keystrokes)
        #expect(sorted[sorted.count / 2] < Self.keystrokeMedianBudget)
        #expect(sorted[sorted.count - 1] < Self.keystrokeMaxBudget)
        print("PERF editor keystroke (\(Self.keystrokes) in 10k lines): \(Self.summary(durations))")
    }

    @Test(.enabled(if: isEnabled, "set KITE_PERF_TESTS=1 to run"))
    func openingABlockCommentAtTheTopOfTenThousandLines() {
        var durations: [Duration] = []
        for _ in 0 ..< Self.runs {
            let harness = EditorHarness(text: Self.swiftText(lines: Self.typingLineCount))
            harness.controller.scrollView.display()
            harness.textView.setSelectedRange(NSRange(location: 0, length: 0))
            durations.append(ContinuousClock().measure {
                harness.type("/*")
                harness.controller.scrollView.displayIfNeeded()
            })
            let line1 = harness.buffer.lineIndex.lineStart(1)
            #expect(harness.color(at: line1) == harness.expected(.comment))
            harness.close()
        }
        print("PERF editor open /* at top of 10k lines: \(Self.summary(durations))")
    }
}

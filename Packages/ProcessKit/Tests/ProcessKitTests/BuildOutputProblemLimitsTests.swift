import CoreKit
@testable import ProcessKit
import Testing

/// Dedup, caps and size limits of `BuildOutputProblemParser` (FR-RUN-04).
struct BuildOutputProblemLimitsTests {
    @Test func duplicatesCollapseAndOrderIsKept() {
        let output = """
        b.swift:2:1: error: second
        a.swift:1:1: warning: first
        b.swift:2:1: error: second
        b.swift:2:1: warning: second
        b.swift:2:2: error: second
        a.swift:1:1: warning: first
        """
        let report = BuildOutputProblemParser().report(for: output)
        #expect(report.problems.map { "\($0.path):\($0.line):\($0.column ?? 0):\($0.severity)" } == [
            "b.swift:2:1:error", "a.swift:1:1:warning", "b.swift:2:1:warning", "b.swift:2:2:error",
        ])
        #expect(report.omittedCount == 0)
        #expect(report.errorCount == 2)
        #expect(report.warningCount == 2)
    }

    @Test func distinctProblemsPastTheCapAreCountedNotListed() {
        let lines = (1 ... 8).map { "f.swift:\($0):1: error: problem \($0)" } + ["f.swift:8:1: error: problem 8"]
        let report = BuildOutputProblemParser(maxProblems: 5).report(for: lines.joined(separator: "\n"))
        #expect(report.problems.map(\.line) == [1, 2, 3, 4, 5])
        #expect(report.omittedCount == 3)
    }

    @Test func defaultCapIsFiveHundred() {
        #expect(ProcessKitLimits.maxBuildProblems == 500)
        let output = (1 ... 600).map { "f.swift:\($0):1: warning: w" }.joined(separator: "\n")
        let report = BuildOutputProblemParser().report(for: output)
        #expect(report.problems.count == 500)
        #expect(report.omittedCount == 100)
    }

    @Test func longLineIsSkippedAndShortOnesStillParse() {
        let long = "long.swift:1:1: error: " + String(repeating: "x", count: ProcessKitLimits.buildOutputMaxLineBytes)
        let report = BuildOutputProblemParser()
            .report(for: [long, "ok.swift:2:3: error: short"].joined(separator: "\n"))
        #expect(report.problems.map(\.path) == ["ok.swift"])
    }

    @Test func lineAtTheLineLimitStillParses() {
        let prefix = "edge.swift:1:1: error: "
        let line = prefix + String(repeating: "y", count: 64 - prefix.utf8.count)
        #expect(BuildOutputProblemParser(maxLineBytes: 64).report(for: line).problems.count == 1)
        #expect(BuildOutputProblemParser(maxLineBytes: 63).report(for: line).problems.isEmpty)
    }

    @Test func outputPastTheByteCapIsNotParsed() {
        let first = "in.swift:1:1: error: inside the cap"
        let second = "out.swift:2:1: error: past the cap"
        let output = first + "\n" + second
        let capped = BuildOutputProblemParser(maxInputBytes: first.utf8.count + 1).report(for: output)
        #expect(capped.problems.map(\.path) == ["in.swift"])
        #expect(capped.omittedCount == 0)
        #expect(BuildOutputProblemParser(maxInputBytes: output.utf8.count).report(for: output).problems.count == 2)
    }

    @Test func twentyThousandLineMixedOutputParses() {
        var lines: [String] = []
        for index in 1 ... 2500 {
            lines.append("[\(index)/2500] Compiling Module File\(index).swift")
            lines.append("/work/Big Project/Sources/File\(index).swift:\(index):4: warning: unused value \(index)")
            lines.append("src/mod\(index).ts(\(index),2): error TS2304: Cannot find name 'x\(index)'.")
            lines.append("   |   noise line \(index) with: colons: inside")
            lines.append("/work/web/file\(index).js: line \(index), col 1, Warning - Unexpected thing. (no-thing)")
            lines.append("\u{1B}[1mfile\(index).c:\(index):1: \u{1B}[31merror: \u{1B}[0mbroken \(index)")
            lines.append("note: plain text without a location \(index)")
            lines.append("")
        }
        #expect(lines.count == 20000)
        let report = BuildOutputProblemParser(maxProblems: 20000).report(for: lines.joined(separator: "\n"))
        #expect(report.problems.count == 10000)
        #expect(report.errorCount == 5000)
        #expect(report.warningCount == 5000)
        #expect(report.problems.filter { $0.code == "TS2304" }.count == 2500)
        let capped = BuildOutputProblemParser().report(for: lines.joined(separator: "\n"))
        #expect(capped.problems.count == 500)
        #expect(capped.omittedCount == 9500)
    }
}

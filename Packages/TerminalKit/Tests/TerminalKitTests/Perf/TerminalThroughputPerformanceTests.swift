import Foundation
import SwiftTerm
import TerminalCore
@testable import TerminalKit
import Testing

/// M1, TE-PERF-01 (brief T17): the generated 50 MB fixtures fed headless into TerminalCore's `TerminalEmulator` at
/// 120 × 40 with 10 000 lines of scrollback, in chunks of the PTY reader's size (`PTYLimits.readChunk`), and the
/// same chunks into SwiftTerm's headless `Terminal` with the same size and scrollback. `ContinuousClock` around the
/// feeding only (the fixture and the chunks are built before). 3 runs, a fresh terminal each. Report only.
@Suite(.serialized, .enabled(if: TermPerfReport.isEnabled, TermPerfReport.disabledComment))
struct TerminalThroughputPerformanceTests {
    static let columns = 120
    static let rows = 40
    static let scrollbackLines = TerminalDefaults.scrollbackLines

    @Test func plainThroughput() {
        measure(.plain)
    }

    @Test func mixedThroughput() {
        measure(.mixed)
    }

    private func measure(_ kind: TermPerfFixture.Kind) {
        let bytes = TermPerfFixture.make(kind)
        let chunks = stride(from: 0, to: bytes.count, by: PTYLimits.readChunk).map {
            Array(bytes[$0 ..< min($0 + PTYLimits.readChunk, bytes.count)])
        }
        let megabytes = Double(bytes.count) / TermPerfReport.bytesPerMegabyte
        var kite: [Double] = []
        var swiftTerm: [Double] = []
        for run in 1 ... TermPerfReport.runs {
            let kiteRate = megabytes / TermPerfReport.seconds(Self.feedKite(chunks))
            TermPerfReport.run("core-\(kind.rawValue)", run: run, [("mbps", kiteRate)])
            kite.append(kiteRate)
            let swiftTermRate = megabytes / TermPerfReport.seconds(Self.feedSwiftTerm(chunks))
            TermPerfReport.run("swiftterm-\(kind.rawValue)", run: run, [("mbps", swiftTermRate)])
            swiftTerm.append(swiftTermRate)
            #expect(kiteRate.isFinite && kiteRate > 0 && swiftTermRate.isFinite && swiftTermRate > 0)
        }
        let note = "\(bytes.count) bytes, \(Self.columns)x\(Self.rows), \(Self.scrollbackLines) scrollback, "
            + "\(PTYLimits.readChunk)-byte chunks"
        TermPerfReport.summary("core-\(kind.rawValue)", unit: "MB/s", values: kite, note: note)
        TermPerfReport.summary("swiftterm-\(kind.rawValue)", unit: "MB/s", values: swiftTerm, note: note)
    }

    private static func feedKite(_ chunks: [[UInt8]]) -> Duration {
        var emulator = TerminalEmulator(columns: columns, rows: rows, scrollbackLines: scrollbackLines)
        let elapsed = ContinuousClock().measure {
            for chunk in chunks {
                emulator.feed(chunk)
            }
        }
        #expect(emulator.scrollbackCount == scrollbackLines, "the fixture fills the scrollback")
        return elapsed
    }

    private static func feedSwiftTerm(_ chunks: [[UInt8]]) -> Duration {
        let delegate = TermPerfSwiftTermDelegate()
        let options = SwiftTerm.TerminalOptions(cols: columns, rows: rows, scrollback: scrollbackLines)
        let terminal = SwiftTerm.Terminal(delegate: delegate, options: options)
        return ContinuousClock().measure {
            for chunk in chunks {
                terminal.feed(byteArray: chunk)
            }
        }
    }
}

import Foundation
@testable import TerminalCore
import Testing

/// Brief T18 fix round 1, item 1 (SEC-03): the time of one worst-case 16 KiB parse slice of each amplifying
/// sequence at the largest grid (`maxColumns` × `maxRows`, the default scrollback full), parsed in one call
/// ("slice", what one lock hold did before the work bound) and with the work bound (`feed(_:workBudget:)` with
/// `TerminalLimits.maxFeedWork`, one call per lock hold; "hold" is the slowest of them). Release only
/// (`make perf-terminal`); asserts that a hold stays within ADR 0031 D10's 50 ms main-thread stall budget.
@Suite(.serialized, .enabled(if: CorePerfReport.isEnabled, CorePerfReport.disabledComment))
struct TerminalAmplificationPerformanceTests {
    /// ADR 0031 D10: the main thread never stalls longer than this.
    static let stallBudgetMilliseconds = 50.0
    static let sliceBytes = 16 * 1024

    @Test(arguments: AmplifyingSequence.allCases)
    func worstCaseSlice(_ sequence: AmplifyingSequence) {
        let payload = Self.payload(repeating: sequence.pattern)
        var sliceTimes: [Double] = []
        var holdTimes: [Double] = []
        for run in 1 ... CorePerfReport.runs {
            var whole = Self.preparedEmulator(setup: sequence.setup)
            let clock = ContinuousClock()
            let slice = clock.measure { whole.feed(payload) }
            var bounded = Self.preparedEmulator(setup: sequence.setup)
            let (holds, slowest) = Self.feedBounded(payload, into: &bounded)
            #expect(bounded.screen.grid == whole.screen.grid)
            #expect(bounded.scrollbackCount == whole.scrollbackCount)
            CorePerfReport.run("amplify-\(sequence.rawValue)", run: run, [
                ("slice-ms", CorePerfReport.milliseconds(slice)),
                ("holds", Double(holds)),
                ("max-hold-ms", slowest),
            ])
            sliceTimes.append(CorePerfReport.milliseconds(slice))
            holdTimes.append(slowest)
        }
        let note = "16 KiB of \(sequence.rawValue) at \(TerminalLimits.maxColumns)x\(TerminalLimits.maxRows), "
            + "scrollback full"
        CorePerfReport.summary("amplify-\(sequence.rawValue)-slice", unit: "ms", values: sliceTimes, note: note)
        CorePerfReport.summary("amplify-\(sequence.rawValue)-hold", unit: "ms", values: holdTimes, note: note)
        #expect((holdTimes.max() ?? 0) <= Self.stallBudgetMilliseconds)
    }

    /// Feeds `payload` in bounded calls; returns the call count and the slowest call in milliseconds.
    private static func feedBounded(_ payload: [UInt8], into emulator: inout TerminalEmulator) -> (Int, Double) {
        let clock = ContinuousClock()
        var start = 0
        var holds = 0
        var slowest = 0.0
        while start < payload.count {
            var parsed = 0
            let time = clock.measure {
                parsed = payload[start...].withUnsafeBufferPointer {
                    emulator.feed($0, workBudget: TerminalLimits.maxFeedWork)
                }
                _ = emulator.takeChanges()
            }
            slowest = max(slowest, CorePerfReport.milliseconds(time))
            holds += 1
            start += parsed
        }
        return (holds, slowest)
    }

    /// Whole copies of `pattern` up to one slice.
    private static func payload(repeating pattern: String) -> [UInt8] {
        let bytes = Array(pattern.utf8)
        return Array([[UInt8]](repeating: bytes, count: sliceBytes / bytes.count).joined())
    }

    /// The largest grid with the default scrollback full of `E` lines and every cell written, then `setup`.
    private static func preparedEmulator(setup: String) -> TerminalEmulator {
        var emulator = TerminalEmulator(columns: TerminalLimits.maxColumns, rows: TerminalLimits.maxRows)
        let fill = Array("\u{1B}#8\u{1B}[\(TerminalLimits.maxRows);1H".utf8)
            + [UInt8](repeating: 0x0A, count: TerminalLimits.maxRows)
        while emulator.scrollbackCount < TerminalDefaults.scrollbackLines {
            emulator.feed(fill)
        }
        emulator.feed(Array("\u{1B}#8".utf8) + Array(setup.utf8))
        _ = emulator.takeChanges()
        return emulator
    }
}

/// The sequences that do much more work than their bytes (brief T18 fix round 1, item 1).
enum AmplifyingSequence: String, CaseIterable, Sendable {
    case rep, repInsert, su, sd, il, dl, ich, dch, ech, ed, el, decaln, lf, ind, ris, altScreen

    /// One copy of the sequence, repeated to fill the slice.
    var pattern: String {
        let csi = "\u{1B}["
        let count = TerminalLimits.maxParameterValue
        switch self {
        case .rep, .repInsert: return "a\(csi)\(count)b"
        case .su: return "\(csi)\(count)S"
        case .sd: return "\(csi)\(count)T"
        case .il: return "\(csi)\(count)L"
        case .dl: return "\(csi)\(count)M"
        case .ich: return "\(csi)\(count)@"
        case .dch: return "\(csi)\(count)P"
        case .ech: return "\(csi)\(count)X"
        case .ed: return "\(csi)2J"
        case .el: return "\(csi)2K"
        case .decaln: return "\u{1B}#8"
        case .lf: return "\n"
        case .ind: return "\u{1B}D"
        case .ris: return "\u{1B}c"
        case .altScreen: return "\(csi)?1049h\(csi)?1049l"
        }
    }

    /// Bytes fed before the clock starts: the cursor where the sequence does the most work.
    var setup: String {
        switch self {
        case .lf, .ind: "\u{1B}[\(TerminalLimits.maxRows);1H"
        case .repInsert: "\u{1B}[H\u{1B}[4h"
        default: "\u{1B}[H"
        }
    }
}

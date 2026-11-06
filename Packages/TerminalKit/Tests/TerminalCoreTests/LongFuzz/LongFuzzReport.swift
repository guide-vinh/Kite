import Foundation

/// The result of a long fuzz run and its grep-able summary lines (brief T18 A):
/// `KITE-FUZZ family=<f> seed=<base> iterations=<n> seconds=<s> crashes=0 hangs=<h> failures=<k> maxInputMs=<m>
/// p99InputMs=<p>` per family (`seconds` is the time spent in that family's inputs, summed over the workers) and a
/// `KITE-FUZZ family=total …` line (`seconds` is the wall time). `crashes` is always 0 in a printed summary: a trap
/// ends the test process, so no summary is printed and the make target fails.
struct LongFuzzReport: Sendable {
    let families: [LongFuzzFamily]
    let stats: [LongFuzzFamily: LongFuzzFamilyStats]
    let incidents: [LongFuzzIncident]
    let wallTime: Duration
    let workers: Int

    func count(_ kind: LongFuzzIncident.Kind, in family: LongFuzzFamily? = nil) -> Int {
        incidents.count { $0.kind == kind && (family == nil || $0.family == family) }
    }

    var summaryLines: [String] {
        let familyLines = families.map { family in
            let stats = stats[family] ?? LongFuzzFamilyStats()
            return "KITE-FUZZ family=\(family.rawValue) seed=\(Self.hex(family.baseSeed)) iterations=\(stats.iterations) "
                + "seconds=\(Self.format(stats.busySeconds)) crashes=0 hangs=\(count(.hang, in: family)) "
                + "failures=\(count(.failure, in: family)) maxInputMs=\(Self.format(stats.maxMilliseconds)) "
                + "p99InputMs=\(Self.format(stats.p99Milliseconds))"
        }
        let all = stats.values
        let iterations = all.reduce(0) { $0 + $1.iterations }
        let maxMilliseconds = all.map(\.maxMilliseconds).max() ?? 0
        let wallSeconds = Double(LongFuzzFamilyStats.microseconds(wallTime)) / Self.microsecondsPerSecond
        let total = "KITE-FUZZ family=total workers=\(workers) iterations=\(iterations) "
            + "seconds=\(Self.format(wallSeconds)) crashes=0 hangs=\(count(.hang)) failures=\(count(.failure)) "
            + "maxInputMs=\(Self.format(maxMilliseconds))"
        return familyLines + [total]
    }

    /// `KITE-FUZZ-PROGRESS elapsed=… <family>=<inputs> … rounds=<r0>,<r1>,… replay-from=<index>`: the round each
    /// worker is in, and the lowest input index not known to have ended (`min(rounds) × workers`). After a trap
    /// (no summary), `make fuzz-terminal-replay FUZZ_REPLAY=all:<replay-from>-<to>` replays from there (Makefile).
    static func progressLine(
        families: [LongFuzzFamily],
        stats: [LongFuzzFamily: LongFuzzFamilyStats],
        rounds: [Int],
        elapsed: Duration
    ) -> String {
        let counts = families.map { "\($0.rawValue)=\(stats[$0]?.iterations ?? 0)" }.joined(separator: " ")
        let roundList = rounds.map(String.init).joined(separator: ",")
        let from = (rounds.min() ?? 0) * rounds.count
        return "KITE-FUZZ-PROGRESS elapsed=\(elapsed) \(counts) rounds=\(roundList) replay-from=\(from)"
    }

    private static let microsecondsPerSecond = 1_000_000.0

    static func hex(_ value: UInt64) -> String {
        "0x" + String(value, radix: 16, uppercase: true)
    }

    private static func format(_ value: Double) -> String {
        String(format: "%.2f", value)
    }
}

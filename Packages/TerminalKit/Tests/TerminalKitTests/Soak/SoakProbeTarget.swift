import Foundation
import Testing

/// What `SoakReplayProbeTests` replays: `KITE_SOAK_PROBE=<fixture>:<mebibytes>` (G10); nil when unset or malformed.
enum SoakProbeTarget {
    static let variable = "KITE_SOAK_PROBE"
    static let disabledComment: Comment = "set KITE_SOAK_PROBE=<fixture>:<MiB> to run"

    static var current: (kind: SoakFixture.Kind, bytes: Int)? {
        let parts = (ProcessInfo.processInfo.environment[variable] ?? "").split(separator: ":")
        guard parts.count == 2, let kind = SoakFixture.Kind(rawValue: String(parts[0])),
              let mebibytes = Double(parts[1]), mebibytes > 0
        else {
            return nil
        }
        return (kind, Int(mebibytes * TermPerfReport.bytesPerMebibyte))
    }
}

/// A failed input of the long fuzz run: an invariant violation or a hang, with what is needed to replay it.
struct LongFuzzIncident: Sendable, Equatable, CustomStringConvertible {
    enum Kind: String, Sendable {
        case failure
        case hang
    }

    let kind: Kind
    let family: LongFuzzFamily
    let index: Int
    let detail: String

    var seed: UInt64 {
        family.seed(index: index)
    }

    /// A grep-able line with the replay command.
    var description: String {
        "KITE-FUZZ-\(kind.rawValue.uppercased()) family=\(family.rawValue) seed=\(LongFuzzReport.hex(seed)) index=\(index) "
            + "replay='make fuzz-terminal-replay FUZZ_REPLAY=\(family.rawValue):\(index)': \(detail)"
    }
}

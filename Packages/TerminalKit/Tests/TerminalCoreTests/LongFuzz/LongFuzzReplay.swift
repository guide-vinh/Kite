/// What `make fuzz-terminal-replay FUZZ_REPLAY=…` replays (brief T18 A; ranges: fix round 1, item 12):
/// `<family>:<index>` one input, `<family>:<from>-<to>` that family's inputs `from … to`, or `all:<from>-<to>` (also
/// `all:<index>`) every family's. Inputs run in the order a worker runs them: index by index, the families in
/// `LongFuzzFamily.allCases` order within one index. A trap in the long run kills the process before its summary;
/// replaying a range of the indices the last progress line names reproduces it, and halving the range finds it.
struct LongFuzzReplay: Equatable, Sendable {
    static let allFamilies = "all"
    /// Separates `from` and `to` in a range.
    static let rangeSeparator: Character = "-"

    let families: [LongFuzzFamily]
    let indices: ClosedRange<Int>

    /// The replay `text` names, or `nil` when it is not one of the forms above.
    static func parse(_ text: String) -> LongFuzzReplay? {
        let parts = text.split(separator: LongFuzzConfiguration.replaySeparator, maxSplits: 1)
        guard parts.count == 2, let indices = indices(String(parts[1])) else {
            return nil
        }
        if parts[0] == allFamilies {
            return LongFuzzReplay(families: LongFuzzFamily.allCases, indices: indices)
        }
        guard let family = LongFuzzFamily(rawValue: String(parts[0])) else {
            return nil
        }
        return LongFuzzReplay(families: [family], indices: indices)
    }

    /// `<index>` or `<from>-<to>` with `0 ≤ from ≤ to`.
    private static func indices(_ text: String) -> ClosedRange<Int>? {
        let bounds = text.split(separator: rangeSeparator, maxSplits: 1, omittingEmptySubsequences: false)
        guard let from = bounds.first.flatMap({ Int($0) }), from >= 0 else {
            return nil
        }
        guard bounds.count == 2 else {
            return from ... from
        }
        guard let to = Int(bounds[1]), to >= from else {
            return nil
        }
        return from ... to
    }

    /// True for one input of one family (the replay prints that input's own line).
    var isSingleInput: Bool {
        families.count == 1 && indices.count == 1
    }

    /// The inputs in replay order.
    var inputs: [(family: LongFuzzFamily, index: Int)] {
        indices.flatMap { index in families.map { (family: $0, index: index) } }
    }

    /// Runs every input with `check` in order; returns the violations in that order.
    func run(
        _ check: (LongFuzzFamily, Int) -> String? = { $0.violation(index: $1) }
    ) -> [(family: LongFuzzFamily, index: Int, violation: String)] {
        inputs.compactMap { input in
            check(input.family, input.index).map { (input.family, input.index, $0) }
        }
    }
}

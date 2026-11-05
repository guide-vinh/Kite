import Foundation

/// Where `VTParser.feed(_:into:)` (the buffer form) delivers its output: every action, and, as one call per run,
/// the runs of printable ASCII met in the ground state (round B1 of brief T17).
///
/// `printASCII(_:)` must leave the target exactly as `apply(.printRun(scalars))` would with the same bytes as
/// scalars: the parser hands a run either way, depending only on where the bytes sit.
protocol VTParserTarget {
    /// Applies one action.
    mutating func apply(_ action: TerminalAction)
    /// Prints `bytes`, all printable ASCII (0x20–0x7E), as a print run.
    mutating func printASCII(_ bytes: UnsafeBufferPointer<UInt8>)
}

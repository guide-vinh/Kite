import Foundation

/// Character set state: the G0 and G1 designations (the final byte of `ESC (` / `ESC )`) and which one is active.
/// Round A keeps the power-on state (ASCII in both, G0 active); designation and SO/SI arrive in round B.
public struct TerminalCharsets: Sendable, Equatable {
    /// Final byte that designates US ASCII.
    public static let asciiDesignator = UInt8(ascii: "B")

    /// The set designated into G0.
    public var g0Designator = asciiDesignator
    /// The set designated into G1.
    public var g1Designator = asciiDesignator
    /// True when G1 is active (after SO), false for G0 (after SI or at power-on).
    public var isG1Active = false

    public init() {}
}

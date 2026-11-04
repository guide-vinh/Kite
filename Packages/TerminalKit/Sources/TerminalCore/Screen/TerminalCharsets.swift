import Foundation

/// Character set state: the G0 and G1 designations (the final byte of `ESC (` / `ESC )`) and which one is active
/// (SO selects G1, SI selects G0). Power-on: ASCII in both, G0 active (TE-SCR-11).
public struct TerminalCharsets: Sendable, Equatable {
    /// Final byte that designates US ASCII.
    public static let asciiDesignator = UInt8(ascii: "B")
    /// Final byte that designates DEC Special Graphics.
    public static let specialGraphicsDesignator = UInt8(ascii: "0")

    /// The set designated into G0.
    public var g0Designator = asciiDesignator
    /// The set designated into G1.
    public var g1Designator = asciiDesignator
    /// True when G1 is active (after SO), false for G0 (after SI or at power-on).
    public var isG1Active = false

    public init() {}

    /// True when the active set is DEC Special Graphics.
    var isSpecialGraphicsActive: Bool {
        (isG1Active ? g1Designator : g0Designator) == Self.specialGraphicsDesignator
    }
}

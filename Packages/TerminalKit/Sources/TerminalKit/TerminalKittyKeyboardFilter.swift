/// Step 50 x1a2: removes the kitty keyboard protocol's sequences from the output SwiftTerm is about to parse, so
/// SwiftTerm never turns the protocol on: `CSI > flags u` (push), `CSI < n u` (pop), `CSI = flags ; mode u` (set) and
/// `CSI ? u` (query, so no `CSI ? flags u` reply goes back and a program's DA1-based check finds no support).
///
/// Why: with any flags pushed SwiftTerm sends Control-C as `CSI 99;5u` (measured, `SwiftTermKittyControlCTests`), which
/// the pty's line discipline does not turn into SIGINT, so a cooked-mode child under a program that left flags pushed
/// cannot be interrupted. SwiftTerm's CSI handlers are internal, so the sequences are taken out before its parser.
///
/// Pure and incremental: a sequence split over chunks is held (only its control bytes, never visible text) and
/// either dropped once `u` ends it or passed on unchanged once another byte shows it is something else. `CSI u`
/// without a prefix (restore cursor) and every other sequence pass unchanged. 7-bit only: SwiftTerm parses UTF-8,
/// where a lone C1 byte is not a control. Bytes are never stored beyond the held prefix, never logged.
struct TerminalKittyKeyboardFilter: Sendable, Equatable {
    private enum State: Sendable, Equatable {
        case ground
        case escape
        case controlSequence
        case parameters
    }

    private enum Byte {
        static let escape: UInt8 = 0x1B
        static let leftBracket = UInt8(ascii: "[")
        static let final = UInt8(ascii: "u")
        static let separator = UInt8(ascii: ";")
        static let digits = UInt8(ascii: "0") ... UInt8(ascii: "9")
        /// `>` push, `<` pop, `=` set, `?` query.
        static let prefixes: Set<UInt8> = [UInt8(ascii: ">"), UInt8(ascii: "<"), UInt8(ascii: "="), UInt8(ascii: "?")]
    }

    private var state = State.ground
    private var held: [UInt8] = []

    /// The bytes of `chunk` (after any held from the previous chunk) minus the kitty keyboard sequences. Returns
    /// `chunk` itself when nothing was held, dropped or is being held.
    mutating func filter(_ chunk: ArraySlice<UInt8>) -> ArraySlice<UInt8> {
        if held.isEmpty, !chunk.contains(Byte.escape) {
            return chunk
        }
        var output: [UInt8] = []
        output.reserveCapacity(chunk.count + held.count)
        var changed = !held.isEmpty
        for byte in chunk {
            changed = step(byte, into: &output) || changed
        }
        changed = changed || !held.isEmpty
        return changed ? output[...] : chunk
    }

    /// Returns true when the byte did not simply go to `output` (held or dropped with a sequence).
    private mutating func step(_ byte: UInt8, into output: inout [UInt8]) -> Bool {
        switch state {
        case .ground:
            return ground(byte, into: &output)
        case .escape:
            return expect(byte == Byte.leftBracket, byte, next: .controlSequence, into: &output)
        case .controlSequence:
            return expect(Byte.prefixes.contains(byte), byte, next: .parameters, into: &output)
        case .parameters:
            if byte == Byte.final {
                held = []
                state = .ground
                return true
            }
            let fits = held.count < TerminalKitLimits.maxHeldKittyKeyboardSequenceBytes
            return expect(
                fits && (Byte.digits.contains(byte) || byte == Byte.separator),
                byte,
                next: .parameters,
                into: &output
            )
        }
    }

    private mutating func ground(_ byte: UInt8, into output: inout [UInt8]) -> Bool {
        guard byte == Byte.escape else {
            output.append(byte)
            return false
        }
        held = [byte]
        state = .escape
        return true
    }

    /// Holds `byte` and moves to `next` when `matches`; otherwise passes the held bytes on and treats `byte` afresh.
    private mutating func expect(
        _ matches: Bool, _ byte: UInt8, next: State, into output: inout [UInt8]
    ) -> Bool {
        if matches {
            held.append(byte)
            state = next
            return true
        }
        output.append(contentsOf: held)
        held = []
        state = .ground
        return ground(byte, into: &output)
    }
}

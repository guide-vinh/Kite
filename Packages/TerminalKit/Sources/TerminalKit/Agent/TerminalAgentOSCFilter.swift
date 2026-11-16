/// Step 50 follow-up f1: takes OSC 9 and OSC 777 (`ESC ] 9 ; … BEL|ST`, `ESC ] 777 ; … BEL|ST`) out of the output
/// SwiftTerm is about to parse and hands their payloads to the agent-signal path itself.
///
/// Why: SwiftTerm's parser (pinned v1.19.0, `EscapeSequenceParser.swift`) ends an OSC string when a chunk **starts**
/// inside it with a byte in 0x80–0x9F, which its "anywhere" table reads as a C1 control; a UTF-8 continuation byte at a
/// PTY read boundary (Vietnamese `ệ` is `E1 BB 87`, U+202E is `E2 80 AE`) therefore lost the notification
/// (`docs/slp/reports/50-peer-x6.md`). Here the whole sequence is collected across chunks first.
///
/// Pure and incremental, like `TerminalKittyKeyboardFilter`: a possible start (`ESC`, `ESC ]`, the number, its `;`)
/// and an open sequence are held, never shown; a complete one is removed and its payload returned; anything that turns
/// out to be something else is passed on unchanged and in order. The payload is what the Kite engine's parser keeps
/// of an OSC string: C0 controls and DEL inside it are dropped (TE-PAR-04). An ESC that is not ST, CAN or SUB ends the
/// sequence as in both parsers: the held bytes pass on unchanged and SwiftTerm decides. A sequence longer than
/// `TerminalKitLimits.maxHeldAgentOSCBytes` is passed on unchanged, so nothing is held forever. 7-bit introducers
/// only (SwiftTerm parses UTF-8, where a lone C1 byte is not a control). Bytes are never logged.
struct TerminalAgentOSCFilter: Sendable, Equatable {
    /// One OSC 9 or 777 taken out of the output: its number and the payload after `number ;`.
    struct Extracted: Sendable, Equatable {
        let number: Int
        let payload: [UInt8]
    }

    /// The bytes to parse and the sequences taken out of them, in order.
    struct Filtered: Sendable, Equatable {
        let output: ArraySlice<UInt8>
        let extracted: [Extracted]
    }

    private enum State: Sendable, Equatable {
        case ground
        case escape
        case number
        case body
        case bodyEscape
    }

    private enum Byte {
        static let escape: UInt8 = 0x1B
        static let rightBracket = UInt8(ascii: "]")
        static let separator = UInt8(ascii: ";")
        static let bel: UInt8 = 0x07
        static let stFinal = UInt8(ascii: "\\")
        static let cancel: UInt8 = 0x18
        static let substitute: UInt8 = 0x1A
        static let delete: UInt8 = 0x7F
        static let c0: ClosedRange<UInt8> = 0x00 ... 0x1F
        static let digits = UInt8(ascii: "0") ... UInt8(ascii: "9")
        static let decimalBase = 10
    }

    /// The OSC numbers taken out (`TerminalAgentSignalParser`'s), and the most digits one of them has.
    private static let numbers: Set<Int> = [
        TerminalAgentSignalParser.notificationNumber, TerminalAgentSignalParser.notifyNumber,
    ]
    private static let maxNumberDigits = String(TerminalAgentSignalParser.notifyNumber).count

    private var state = State.ground
    /// The raw bytes of the held start or sequence, introducer included.
    private var held: [UInt8] = []
    private var number = 0
    private var digitCount = 0
    /// Where the payload starts in `held`.
    private var payloadStart = 0

    /// The bytes of `chunk` (after any held from the previous chunk) minus the complete OSC 9 and 777 sequences.
    /// Returns `chunk` itself, and nothing extracted, when nothing was held, removed or is being held.
    mutating func filter(_ chunk: ArraySlice<UInt8>) -> Filtered {
        if held.isEmpty, !chunk.contains(Byte.escape) {
            return Filtered(output: chunk, extracted: [])
        }
        var output: [UInt8] = []
        output.reserveCapacity(chunk.count + held.count)
        var extracted: [Extracted] = []
        var changed = !held.isEmpty
        for byte in chunk {
            changed = step(byte, into: &output, extracted: &extracted) || changed
        }
        changed = changed || !held.isEmpty
        return Filtered(output: changed ? output[...] : chunk, extracted: extracted)
    }

    /// Returns true when the byte did not simply go to `output` (held, or removed with a sequence).
    private mutating func step(_ byte: UInt8, into output: inout [UInt8], extracted: inout [Extracted]) -> Bool {
        switch state {
        case .ground:
            return ground(byte, into: &output)
        case .escape:
            return hold(if: byte == Byte.rightBracket, byte, next: .number, into: &output)
        case .number:
            return numberByte(byte, into: &output)
        case .body:
            return bodyByte(byte, into: &output, extracted: &extracted)
        case .bodyEscape:
            guard byte == Byte.stFinal else {
                // ESC then not `\`: the string ends unfinished (SwiftTerm decides) and the ESC starts afresh.
                output.append(contentsOf: held.dropLast())
                reset()
                _ = ground(Byte.escape, into: &output)
                _ = step(byte, into: &output, extracted: &extracted)
                return true
            }
            finish(into: &extracted)
            return true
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

    private mutating func numberByte(_ byte: UInt8, into output: inout [UInt8]) -> Bool {
        if Byte.digits.contains(byte), digitCount < Self.maxNumberDigits {
            number = number * Byte.decimalBase + Int(byte - Byte.digits.lowerBound)
            digitCount += 1
            return hold(if: true, byte, next: .number, into: &output)
        }
        guard byte == Byte.separator, digitCount > 0, Self.numbers.contains(number) else {
            return passHeld(then: byte, into: &output)
        }
        held.append(byte)
        payloadStart = held.count
        state = .body
        return true
    }

    private mutating func bodyByte(_ byte: UInt8, into output: inout [UInt8], extracted: inout [Extracted]) -> Bool {
        switch byte {
        case Byte.bel:
            finish(into: &extracted)
            return true
        case Byte.escape:
            return hold(if: true, byte, next: .bodyEscape, into: &output)
        case Byte.cancel, Byte.substitute:
            return passHeld(then: byte, into: &output) // Both parsers abort the string here.
        default:
            guard held.count < TerminalKitLimits.maxHeldAgentOSCBytes else {
                return passHeld(then: byte, into: &output) // Over-long: SwiftTerm gets it as before.
            }
            return hold(if: true, byte, next: .body, into: &output)
        }
    }

    /// Holds `byte` and moves to `next` when `matches`; otherwise passes the held bytes on and treats `byte` afresh.
    private mutating func hold(if matches: Bool, _ byte: UInt8, next: State, into output: inout [UInt8]) -> Bool {
        guard matches else {
            return passHeld(then: byte, into: &output)
        }
        held.append(byte)
        state = next
        return true
    }

    /// Passes the held bytes on unchanged, then treats `byte` as in ground. Always true: held bytes moved.
    private mutating func passHeld(then byte: UInt8, into output: inout [UInt8]) -> Bool {
        output.append(contentsOf: held)
        reset()
        _ = ground(byte, into: &output)
        return true
    }

    /// Removes the complete sequence and keeps its payload, less C0 controls and DEL (the Kite engine's rule).
    private mutating func finish(into extracted: inout [Extracted]) {
        let end = state == .bodyEscape ? held.count - 1 : held.count
        let payload = held[payloadStart ..< end].filter { !Byte.c0.contains($0) && $0 != Byte.delete }
        extracted.append(Extracted(number: number, payload: payload))
        reset()
    }

    private mutating func reset() {
        held = []
        state = .ground
        number = 0
        digitCount = 0
        payloadStart = 0
    }
}

/// Watches the output SwiftTerm is about to parse for the two sequences that decide whose cursor style is shown:
/// DECSCUSR (`CSI Ps SP q`, the program picks a style; 0 means "the terminal's own", which is the user's setting) and
/// RIS (`ESC c`, a full reset back to the setting). SwiftTerm resolves DECSCUSR 0 to a blinking block and keeps the
/// style over RIS, and exposes no hook for either, so `KiteTerminalView` reads them here and applies the setting.
///
/// Pure and incremental: a sequence split over two chunks is found. Only 7-bit sequences are recognised (SwiftTerm
/// parses UTF-8, where a lone C1 byte is not a control). Bytes are never stored or logged.
struct TerminalCursorStyleScanner: Sendable, Equatable {
    enum Event: Sendable, Equatable {
        /// DECSCUSR with its first parameter (missing = 0).
        case setStyle(Int)
        /// RIS.
        case reset
    }

    private enum State: Sendable, Equatable {
        case ground
        case escape
        case parameters
        case space
        case ignoredSequence
    }

    private enum Byte {
        static let escape: UInt8 = 0x1B
        static let cancel: UInt8 = 0x18
        static let substitute: UInt8 = 0x1A
        static let leftBracket = UInt8(ascii: "[")
        static let reset = UInt8(ascii: "c")
        static let space = UInt8(ascii: " ")
        static let separator = UInt8(ascii: ";")
        static let styleFinal = UInt8(ascii: "q")
        static let digits = UInt8(ascii: "0") ... UInt8(ascii: "9")
        static let intermediates: ClosedRange<UInt8> = 0x20 ... 0x2F
        static let finals: ClosedRange<UInt8> = 0x40 ... 0x7E
    }

    private var state = State.ground
    private var parameter = 0
    private var isFirstParameterDone = false

    /// Feeds `bytes`; returns the last cursor-style event they completed, if any (a later one replaces an earlier one).
    mutating func scan(_ bytes: some Sequence<UInt8>) -> Event? {
        var last: Event?
        for byte in bytes {
            if let event = step(byte) {
                last = event
            }
        }
        return last
    }

    private mutating func step(_ byte: UInt8) -> Event? {
        if byte == Byte.escape {
            state = .escape
            return nil
        }
        if byte == Byte.cancel || byte == Byte.substitute {
            state = .ground
            return nil
        }
        switch state {
        case .ground:
            return nil
        case .escape:
            return stepEscape(byte)
        case .parameters:
            stepParameters(byte)
            return nil
        case .space:
            return stepSpace(byte)
        case .ignoredSequence:
            if Byte.finals.contains(byte) {
                state = .ground
            }
            return nil
        }
    }

    private mutating func stepEscape(_ byte: UInt8) -> Event? {
        switch byte {
        case Byte.leftBracket:
            state = .parameters
            parameter = 0
            isFirstParameterDone = false
            return nil
        case Byte.reset:
            state = .ground
            return .reset
        default:
            state = .ground
            return nil
        }
    }

    private mutating func stepParameters(_ byte: UInt8) {
        switch byte {
        case Byte.digits:
            if !isFirstParameterDone {
                let digit = Int(byte - Byte.digits.lowerBound)
                parameter = min(parameter * 10 + digit, TerminalKitLimits.maxScannedCursorStyleParameter)
            }
        case Byte.separator:
            isFirstParameterDone = true
        case Byte.space:
            state = .space
        case Byte.finals:
            state = .ground
        case Byte.intermediates, 0x3C ... 0x3F:
            state = .ignoredSequence // another intermediate, or a private marker: not DECSCUSR
        default:
            return // C0 controls run inside a sequence without ending it
        }
    }

    private mutating func stepSpace(_ byte: UInt8) -> Event? {
        switch byte {
        case Byte.styleFinal:
            state = .ground
            return .setStyle(parameter)
        case Byte.finals:
            state = .ground
        case Byte.intermediates, Byte.digits, Byte.separator:
            state = .ignoredSequence
        default:
            break
        }
        return nil
    }
}

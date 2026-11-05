import Foundation

/// A VT500-style escape-sequence parser that turns raw PTY bytes into typed `TerminalAction`s (ADR 0031 D3).
///
/// Follows the published DEC/ANSI parser state diagram, with UTF-8 decoded in the ground state. Partial UTF-8
/// sequences, escape sequences and strings survive across `feed` calls, so any split of the input gives the same
/// actions once adjacent `.printRun`s are joined. Pure value type: no I/O, no logging.
public struct VTParser: Sendable {
    /// Receives actions in order.
    typealias ActionSink = (TerminalAction) -> Void

    var state: ParserState = .ground
    var decoder = UTF8StreamDecoder()
    var collector = SequenceCollector()
    /// OSC payload or DCS data collected so far.
    var stringBuffer: [UInt8] = []
    /// True when the current OSC or DCS outgrew its limit: it is no longer buffered and is dropped at its end.
    var stringIsOverLimit = false
    /// The final byte of the DCS header whose data is being collected.
    var dcsFinal: UInt8?
    /// Printable scalars not yet handed to the sink; always empty between `feed` calls.
    var pendingPrintRun: [Unicode.Scalar] = []

    /// Scalars of print-run storage kept between runs (round B1 of brief T17); larger buffers are freed.
    static let retainedPrintRunCapacity = 1024

    public init() {}

    /// True when no sequence, string or partial UTF-8 character is in progress.
    public var isInGround: Bool {
        state == .ground && !decoder.hasPendingSequence
    }

    /// Bytes currently held: partial UTF-8, private marker, parameter numbers, intermediates and string buffers.
    var bufferedByteCount: Int {
        decoder.pendingByteCount + collector.heldCount + stringBuffer.count
    }

    /// Parses `bytes`, handing each action to `sink` in order.
    public mutating func feed(_ bytes: some Sequence<UInt8>, into sink: (TerminalAction) -> Void) {
        // Iterate a contiguous buffer directly when the sequence has one (arrays, slices, Data): it avoids a
        // generic iterator call per byte.
        let handledContiguously: Void? = bytes.withContiguousStorageIfAvailable { buffer in
            for byte in buffer {
                process(byte, sink)
            }
        }
        if handledContiguously == nil {
            for byte in bytes {
                process(byte, sink)
            }
        }
        flushPrintRun(sink)
    }

    /// Parses `bytes` and returns the actions in order.
    public mutating func feed(_ bytes: some Sequence<UInt8>) -> [TerminalAction] {
        var actions: [TerminalAction] = []
        feed(bytes) { actions.append($0) }
        return actions
    }

    mutating func process(_ byte: UInt8, _ sink: ActionSink) {
        switch state {
        case .ground:
            // Ground handles ESC, CAN and SUB itself, after ending any partial UTF-8 sequence.
            processGround(byte, sink)
        default:
            if !processAnywhere(byte, sink) {
                processInSequence(byte, sink)
            }
        }
    }

    private mutating func processInSequence(_ byte: UInt8, _ sink: ActionSink) {
        switch state {
        case .ground: processGround(byte, sink)
        case .escape: processEscape(byte, sink)
        case .escapeIntermediate: processEscapeIntermediate(byte, sink)
        case .csiEntry, .csiParam, .csiIntermediate, .csiIgnore: processCSI(byte, sink)
        case .dcsEntry, .dcsParam, .dcsIntermediate: processDCSHeader(byte, sink)
        case .dcsPassthrough, .dcsIgnore, .oscString, .sosPmApcString: processString(byte, sink)
        case .oscStringEscape, .dcsPassthroughEscape, .dcsIgnoreEscape, .sosPmApcStringEscape:
            processStringEscape(byte, sink)
        }
    }

    /// Transitions that apply in every state but ground: CAN and SUB abort and execute; ESC starts an escape
    /// sequence, or inside a string the ST that may end it. Returns true when the byte was handled.
    private mutating func processAnywhere(_ byte: UInt8, _ sink: ActionSink) -> Bool {
        switch byte {
        case ParserByte.can, ParserByte.sub:
            enterGround()
            emit(.execute(byte), sink)
            return true
        case ParserByte.esc:
            if let escapeState = state.stringEscapeState {
                state = escapeState
            } else {
                enterEscape()
            }
            return true
        default:
            return false
        }
    }

    // MARK: Shared helpers

    mutating func enterGround() {
        state = .ground
        collector.clear()
        clearStringBuffer()
    }

    mutating func enterEscape() {
        state = .escape
        collector.clear()
        clearStringBuffer()
    }

    mutating func clearStringBuffer() {
        stringBuffer = []
        stringIsOverLimit = false
        dcsFinal = nil
    }

    /// Appends one byte to the OSC payload or DCS data, or marks the string over its limit.
    mutating func bufferStringByte(_ byte: UInt8, limit: Int) {
        guard !stringIsOverLimit else {
            return
        }
        guard stringBuffer.count < limit else {
            stringIsOverLimit = true
            stringBuffer = []
            return
        }
        stringBuffer.append(byte)
    }

    /// Executes a C0 control without leaving the current state.
    mutating func execute(_ byte: UInt8, _ sink: ActionSink) {
        emit(.execute(byte), sink)
    }

    mutating func emit(_ action: TerminalAction, _ sink: ActionSink) {
        flushPrintRun(sink)
        sink(action)
    }

    mutating func flushPrintRun(_ sink: ActionSink) {
        guard !pendingPrintRun.isEmpty else {
            return
        }
        sink(.printRun(pendingPrintRun))
        // The action is gone once the sink returns, so the buffer is unique again: a small one is kept for the next
        // run (no allocation per run), a large one is freed.
        pendingPrintRun.removeAll(keepingCapacity: pendingPrintRun.capacity <= Self.retainedPrintRunCapacity)
    }
}

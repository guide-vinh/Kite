import Foundation

/// A streaming UTF-8 decoder that keeps a partial sequence across calls (ADR 0031 D3, TE-PAR-02/03).
///
/// Ill-formed input is replaced with U+FFFD using the "maximal subpart" practice of the Unicode Standard ch. 3:
/// a maximal prefix of a well-formed sequence (Table 3-7) that is cut short becomes one U+FFFD, and the byte that
/// cut it short is then decoded afresh; any byte that cannot start a sequence becomes one U+FFFD on its own.
public struct UTF8StreamDecoder: Sendable, Equatable {
    /// Bits of the scalar collected so far.
    private var partialValue: UInt32 = 0
    /// Continuation bytes still needed; 0 when no sequence is in progress.
    private var remainingContinuations = 0
    /// Bytes of the sequence in progress (lead plus continuations seen).
    public private(set) var pendingByteCount = 0
    /// Allowed bounds for the next continuation byte (narrower after `E0`, `ED`, `F0`, `F4`).
    private var nextByteFirst = UTF8Byte.continuationFirst
    private var nextByteLast = UTF8Byte.continuationLast

    public init() {}

    /// True when a multi-byte sequence has started but is not complete.
    public var hasPendingSequence: Bool {
        remainingContinuations > 0
    }

    /// Decodes one byte.
    public mutating func decode(_ byte: UInt8) -> UTF8DecodeResult {
        guard hasPendingSequence else {
            return start(byte)
        }
        guard byte >= nextByteFirst, byte <= nextByteLast else {
            // The maximal subpart ends here: one U+FFFD for it, then the byte starts afresh.
            reset()
            var result = start(byte)
            result.replacementCount += 1
            return result
        }
        partialValue = (partialValue << UTF8Byte.bitsPerContinuation) | UInt32(byte & UTF8Byte.continuationMask)
        remainingContinuations -= 1
        pendingByteCount += 1
        nextByteFirst = UTF8Byte.continuationFirst
        nextByteLast = UTF8Byte.continuationLast
        guard remainingContinuations == 0 else {
            return UTF8DecodeResult()
        }
        let value = partialValue
        reset()
        // Table 3-7 rules out surrogates and values above U+10FFFF, so the fallback is never used.
        return UTF8DecodeResult(scalar: Unicode.Scalar(value) ?? UTF8Byte.replacement)
    }

    /// Ends a partial sequence early (a control byte arrived). Returns true when one was pending, in which case the
    /// caller emits one U+FFFD for it.
    public mutating func finishPendingSequence() -> Bool {
        let hadPending = hasPendingSequence
        reset()
        return hadPending
    }

    private mutating func start(_ byte: UInt8) -> UTF8DecodeResult {
        if byte < UTF8Byte.firstNonASCII {
            return UTF8DecodeResult(scalar: Unicode.Scalar(byte))
        }
        if byte < UTF8Byte.twoByteLeadFirst || byte > UTF8Byte.fourByteLeadLast {
            // A lone continuation byte, C0, C1 or F5–FF: never part of a well-formed sequence.
            return UTF8DecodeResult(replacementCount: 1)
        }
        if byte < UTF8Byte.threeByteLeadFirst {
            begin(value: byte & UTF8Byte.twoByteLeadMask, continuations: UTF8Byte.twoByteContinuations)
        } else if byte < UTF8Byte.fourByteLeadFirst {
            begin(value: byte & UTF8Byte.threeByteLeadMask, continuations: UTF8Byte.threeByteContinuations)
        } else {
            begin(value: byte & UTF8Byte.fourByteLeadMask, continuations: UTF8Byte.fourByteContinuations)
        }
        narrowSecondByte(after: byte)
        return UTF8DecodeResult()
    }

    /// Applies the special second-byte bounds of Table 3-7.
    private mutating func narrowSecondByte(after lead: UInt8) {
        switch lead {
        case UTF8Byte.threeByteOverlongLead: nextByteFirst = UTF8Byte.afterThreeByteOverlongLeadFirst
        case UTF8Byte.surrogateLead: nextByteLast = UTF8Byte.afterSurrogateLeadLast
        case UTF8Byte.fourByteOverlongLead: nextByteFirst = UTF8Byte.afterFourByteOverlongLeadFirst
        case UTF8Byte.maxScalarLead: nextByteLast = UTF8Byte.afterMaxScalarLeadLast
        default: break
        }
    }

    private mutating func begin(value: UInt8, continuations: Int) {
        partialValue = UInt32(value)
        remainingContinuations = continuations
        pendingByteCount = 1
        nextByteFirst = UTF8Byte.continuationFirst
        nextByteLast = UTF8Byte.continuationLast
    }

    private mutating func reset() {
        partialValue = 0
        remainingContinuations = 0
        pendingByteCount = 0
        nextByteFirst = UTF8Byte.continuationFirst
        nextByteLast = UTF8Byte.continuationLast
    }
}

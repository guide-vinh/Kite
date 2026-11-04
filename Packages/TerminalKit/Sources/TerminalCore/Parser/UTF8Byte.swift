import Foundation

/// Byte bounds and bit masks of well-formed UTF-8 (Unicode Standard ch. 3, Table 3-7). Bounds are plain values,
/// compared directly, because `ClosedRange.contains` is a generic call per byte in debug builds.
enum UTF8Byte {
    /// First byte that is not a single-byte (ASCII) scalar.
    static let firstNonASCII: UInt8 = 0x80
    /// Ordinary continuation bytes are 80–BF.
    static let continuationFirst: UInt8 = 0x80
    static let continuationLast: UInt8 = 0xBF
    /// Lead bytes: C2–DF two-byte, E0–EF three-byte, F0–F4 four-byte. C0 and C1 would only give overlong forms;
    /// F5–FF would exceed U+10FFFF.
    static let twoByteLeadFirst: UInt8 = 0xC2
    static let threeByteLeadFirst: UInt8 = 0xE0
    static let fourByteLeadFirst: UInt8 = 0xF0
    static let fourByteLeadLast: UInt8 = 0xF4

    /// `E0` needs a second byte A0–BF (lower ones are overlong).
    static let threeByteOverlongLead: UInt8 = 0xE0
    static let afterThreeByteOverlongLeadFirst: UInt8 = 0xA0
    /// `ED` needs a second byte 80–9F (higher ones encode surrogates).
    static let surrogateLead: UInt8 = 0xED
    static let afterSurrogateLeadLast: UInt8 = 0x9F
    /// `F0` needs a second byte 90–BF (lower ones are overlong).
    static let fourByteOverlongLead: UInt8 = 0xF0
    static let afterFourByteOverlongLeadFirst: UInt8 = 0x90
    /// `F4` needs a second byte 80–8F (higher ones exceed U+10FFFF).
    static let maxScalarLead: UInt8 = 0xF4
    static let afterMaxScalarLeadLast: UInt8 = 0x8F

    /// Payload bits of a two-, three- and four-byte lead byte.
    static let twoByteLeadMask: UInt8 = 0x1F
    static let threeByteLeadMask: UInt8 = 0x0F
    static let fourByteLeadMask: UInt8 = 0x07
    /// Payload bits of a continuation byte, and how many there are.
    static let continuationMask: UInt8 = 0x3F
    static let bitsPerContinuation: UInt32 = 6

    /// Continuation bytes that follow a two-, three- and four-byte lead.
    static let twoByteContinuations = 1
    static let threeByteContinuations = 2
    static let fourByteContinuations = 3
    /// Most bytes a sequence can hold before it completes (the lead plus all but the last continuation).
    static let maxPendingBytes = fourByteContinuations

    /// U+FFFD REPLACEMENT CHARACTER.
    static let replacement: Unicode.Scalar = "\u{FFFD}"
}

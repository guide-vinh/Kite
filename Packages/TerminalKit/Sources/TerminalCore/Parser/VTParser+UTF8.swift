import Foundation

/// The whole-character UTF-8 path of the buffer feed (RESTOREPERF): in the ground state with no partial character,
/// a complete, well-formed two- or three-byte character is decoded at once and added to the print run, instead of
/// one byte at a time through `process(_:_:)` and the stream decoder (three calls deep per byte in debug builds, paid
/// for every CJK or accented character of a restored tab). Only characters the decoder takes without a special
/// rule are decoded here: no `E0` or `ED` lead (their narrower second-byte bounds), no four-byte character and no
/// C1 code point. Everything else goes byte by byte, so the print run is the same either way.
extension VTParser {
    /// The scalar of the character at `buffer[index]` and its length in bytes, when it is a complete two- or
    /// three-byte character this path decodes (see above); `nil` otherwise.
    static func wholeCharacter(
        in buffer: UnsafeBufferPointer<UInt8>,
        at index: Int
    ) -> (scalar: Unicode.Scalar, length: Int)? {
        let lead = buffer[index]
        if lead >= UTF8Byte.twoByteLeadFirst, lead < UTF8Byte.threeByteLeadFirst {
            guard let low = continuation(in: buffer, at: index + 1) else {
                return nil
            }
            let value = UInt32(lead & UTF8Byte.twoByteLeadMask) << UTF8Byte.bitsPerContinuation | low
            guard !ParserByte.isC1Scalar(value), let scalar = Unicode.Scalar(value) else {
                return nil
            }
            return (scalar, UTF8Byte.twoByteContinuations + 1)
        }
        guard lead > UTF8Byte.threeByteOverlongLead, lead < UTF8Byte.fourByteLeadFirst, lead != UTF8Byte.surrogateLead,
              let middle = continuation(in: buffer, at: index + 1),
              let low = continuation(in: buffer, at: index + 2)
        else {
            return nil
        }
        let bits = UTF8Byte.bitsPerContinuation
        let value = UInt32(lead & UTF8Byte.threeByteLeadMask) << (bits + bits) | middle << bits | low
        guard let scalar = Unicode.Scalar(value) else {
            return nil
        }
        return (scalar, UTF8Byte.threeByteContinuations + 1)
    }

    /// The payload bits of the ordinary continuation byte (80–BF) at `buffer[index]`; `nil` past the end or for any
    /// other byte.
    private static func continuation(in buffer: UnsafeBufferPointer<UInt8>, at index: Int) -> UInt32? {
        guard index < buffer.count else {
            return nil
        }
        let byte = buffer[index]
        guard byte >= UTF8Byte.continuationFirst, byte <= UTF8Byte.continuationLast else {
            return nil
        }
        return UInt32(byte & UTF8Byte.continuationMask)
    }
}

import CoreKit

/// The byte order marks Kite reads and writes.
enum ByteOrderMark {
    static let utf8: [UInt8] = [0xEF, 0xBB, 0xBF]
    static let utf16LittleEndian: [UInt8] = [0xFF, 0xFE]
    static let utf16BigEndian: [UInt8] = [0xFE, 0xFF]

    /// The mark written at the start of a file in `encoding`.
    static func bytes(for encoding: TextEncodingKind) -> [UInt8] {
        switch encoding {
        case .utf8: utf8
        case .utf16LittleEndian: utf16LittleEndian
        case .utf16BigEndian: utf16BigEndian
        }
    }
}

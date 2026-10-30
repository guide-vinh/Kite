import CoreKit
import Foundation

/// Encodes text in a file's encoding, adding its byte order mark if it had one (pure).
enum TextFileEncoder {
    static func encode(_ text: String, encoding: TextEncodingKind, hasByteOrderMark: Bool) -> Data {
        var data = Data()
        if hasByteOrderMark {
            data.append(contentsOf: ByteOrderMark.bytes(for: encoding))
        }
        switch encoding {
        case .utf8:
            data.append(contentsOf: text.utf8)
        case .utf16LittleEndian:
            appendUTF16(text, to: &data) { $0.littleEndian }
        case .utf16BigEndian:
            appendUTF16(text, to: &data) { $0.bigEndian }
        }
        return data
    }

    private static func appendUTF16(_ text: String, to data: inout Data, order: (UInt16) -> UInt16) {
        data.reserveCapacity(data.count + text.utf16.count * MemoryLayout<UInt16>.size)
        for unit in text.utf16 {
            withUnsafeBytes(of: order(unit)) { data.append(contentsOf: $0) }
        }
    }
}

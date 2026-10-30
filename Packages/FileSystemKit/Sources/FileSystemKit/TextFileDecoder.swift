import CoreKit
import Foundation

/// Decides whether bytes are text and decodes them (pure).
///
/// Rules: a UTF-8 BOM means UTF-8; `FF FE` UTF-16 LE; `FE FF` UTF-16 BE. Otherwise a NUL byte in the first
/// `TextFileSniffing.sampleSize` bytes means binary, and the bytes must be strictly valid UTF-8 (else binary).
/// BOM-less UTF-16 is binary (it contains NUL bytes). Decoding never repairs bytes: anything that would need a
/// replacement character is binary, so a later save cannot silently change the file.
enum TextFileDecoder {
    static func decode(_ data: Data) -> DecodedTextFile {
        let bytes = [UInt8](data)
        if bytes.starts(with: ByteOrderMark.utf8) {
            return decodeUTF8(bytes.dropFirst(ByteOrderMark.utf8.count), hasByteOrderMark: true)
        }
        if bytes.starts(with: ByteOrderMark.utf16LittleEndian) {
            return decodeUTF16(bytes.dropFirst(ByteOrderMark.utf16LittleEndian.count), encoding: .utf16LittleEndian)
        }
        if bytes.starts(with: ByteOrderMark.utf16BigEndian) {
            return decodeUTF16(bytes.dropFirst(ByteOrderMark.utf16BigEndian.count), encoding: .utf16BigEndian)
        }
        if bytes.prefix(TextFileSniffing.sampleSize).contains(TextFileSniffing.nulByte) {
            return .binary
        }
        return decodeUTF8(bytes[...], hasByteOrderMark: false)
    }

    private static func decodeUTF8(_ bytes: ArraySlice<UInt8>, hasByteOrderMark: Bool) -> DecodedTextFile {
        let text = String(decoding: bytes, as: UTF8.self)
        // `String(decoding:)` repairs invalid input with U+FFFD; a difference means the bytes were not valid UTF-8.
        guard text.utf8.elementsEqual(bytes) else {
            return .binary
        }
        return makeText(text, encoding: .utf8, hasByteOrderMark: hasByteOrderMark)
    }

    private static func decodeUTF16(_ bytes: ArraySlice<UInt8>, encoding: TextEncodingKind) -> DecodedTextFile {
        let unitSize = MemoryLayout<UInt16>.size
        guard bytes.count.isMultiple(of: unitSize) else {
            return .binary
        }
        let units: [UInt16] = Array(bytes).withUnsafeBytes { raw in
            stride(from: 0, to: raw.count, by: unitSize).map { offset in
                let unit = raw.loadUnaligned(fromByteOffset: offset, as: UInt16.self)
                return encoding == .utf16BigEndian ? UInt16(bigEndian: unit) : UInt16(littleEndian: unit)
            }
        }
        let text = String(decoding: units, as: UTF16.self)
        // Unpaired surrogates are repaired with U+FFFD; a difference means the bytes were not valid UTF-16.
        guard text.utf16.elementsEqual(units) else {
            return .binary
        }
        return makeText(text, encoding: encoding, hasByteOrderMark: true)
    }

    private static func makeText(_ raw: String, encoding: TextEncodingKind, hasByteOrderMark: Bool) -> DecodedTextFile {
        let lineEnding = LineEndingConverter.detect(in: raw)
        let format = TextFileFormat(encoding: encoding, hasByteOrderMark: hasByteOrderMark, lineEnding: lineEnding)
        return .text(LineEndingConverter.normalize(raw, from: lineEnding), format)
    }
}

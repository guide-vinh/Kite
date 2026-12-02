/// Finds the top-level `"type":"…"` of a transcript line without decoding it (design §3), so bookkeeping lines
/// (`api-request*`, `attachment`, …) are skipped before any JSON decode. It scans bytes, tracking nesting and strings,
/// and stops at the first `type` key of the outer object. Pure.
enum ClaudeChatLineType {
    private static let quote = UInt8(ascii: "\"")
    private static let backslash = UInt8(ascii: "\\")
    private static let typeKey = Array("type".utf8)

    /// The outer object's `type` value, or nil when the line has none (or is not an object).
    static func of(_ line: some Collection<UInt8>) -> String? {
        let found: String?? = line.withContiguousStorageIfAvailable { scan($0) }
        if let found {
            return found
        }
        return Array(line).withUnsafeBufferPointer { scan($0) }
    }

    private static func scan(_ bytes: UnsafeBufferPointer<UInt8>) -> String? {
        var depth = 0
        var lastStructural = UInt8(0)
        var index = 0
        while index < bytes.count {
            let byte = bytes[index]
            switch byte {
            case UInt8(ascii: "{"), UInt8(ascii: "["):
                depth += 1
                lastStructural = byte
            case UInt8(ascii: "}"), UInt8(ascii: "]"):
                depth -= 1
                lastStructural = byte
            case UInt8(ascii: ","), UInt8(ascii: ":"):
                lastStructural = byte
            case quote:
                let end = stringEnd(bytes, from: index + 1)
                let isKey = depth == 1 && (lastStructural == UInt8(ascii: "{") || lastStructural == UInt8(ascii: ","))
                if isKey, isTypeKey(bytes, start: index + 1, end: end) {
                    return value(bytes, after: end + 1)
                }
                index = end
            default:
                break
            }
            index += 1
        }
        return nil
    }

    /// The index of the closing quote of the string starting at `start` (or the end of the buffer).
    private static func stringEnd(_ bytes: UnsafeBufferPointer<UInt8>, from start: Int) -> Int {
        var index = start
        while index < bytes.count {
            let byte = bytes[index]
            if byte == backslash {
                index += 2
                continue
            }
            if byte == quote {
                return index
            }
            index += 1
        }
        return bytes.count
    }

    private static func isTypeKey(_ bytes: UnsafeBufferPointer<UInt8>, start: Int, end: Int) -> Bool {
        end - start == typeKey.count && zip(bytes[start ..< end], typeKey).allSatisfy { $0 == $1 }
    }

    /// The string value after a key's closing quote: `: "value"`, whitespace allowed. Nil when it is not a string.
    private static func value(_ bytes: UnsafeBufferPointer<UInt8>, after start: Int) -> String? {
        var index = start
        var sawColon = false
        while index < bytes.count {
            let byte = bytes[index]
            if byte == UInt8(ascii: ":"), !sawColon {
                sawColon = true
            } else if byte == quote, sawColon {
                let end = stringEnd(bytes, from: index + 1)
                guard end < bytes.count else {
                    return nil
                }
                return String(decoding: bytes[(index + 1) ..< end], as: UTF8.self)
            } else if !isWhitespace(byte) {
                return nil
            }
            index += 1
        }
        return nil
    }

    private static func isWhitespace(_ byte: UInt8) -> Bool {
        byte == UInt8(ascii: " ") || byte == UInt8(ascii: "\t") || byte == UInt8(ascii: "\r")
            || byte == UInt8(ascii: "\n")
    }
}

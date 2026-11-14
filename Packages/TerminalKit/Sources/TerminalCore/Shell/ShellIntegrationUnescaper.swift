import Foundation

/// Reverses the escaping of a shell integration value (VS Code's rules, brief 49 Peer 1): `\\` is one backslash and
/// `\xHH` (two hex digits, either case) the byte `HH`. Any other backslash is malformed.
enum ShellIntegrationUnescaper {
    private static let backslash = UInt8(ascii: "\\")
    private static let hexMarker = UInt8(ascii: "x")
    private static let hexDigitCount = 2
    private static let hexBase = 16

    /// The unescaped bytes of `value`, or `nil` when it is malformed or unescapes to more than `limit` bytes.
    static func unescape(_ value: ArraySlice<UInt8>, limit: Int) -> [UInt8]? {
        var bytes: [UInt8] = []
        bytes.reserveCapacity(min(value.count, limit))
        var index = value.startIndex
        while index < value.endIndex {
            let byte = value[index]
            index += 1
            if byte == backslash {
                guard let escaped = escapedByte(in: value, at: index) else {
                    return nil
                }
                bytes.append(escaped.byte)
                index = escaped.next
            } else {
                bytes.append(byte)
            }
            guard bytes.count <= limit else {
                return nil
            }
        }
        return bytes
    }

    /// The byte an escape starting at `index` (just after its backslash) stands for, and the index after it.
    private static func escapedByte(in value: ArraySlice<UInt8>, at index: Int) -> (byte: UInt8, next: Int)? {
        guard index < value.endIndex else {
            return nil
        }
        if value[index] == backslash {
            return (backslash, index + 1)
        }
        let digitsStart = index + 1
        let digitsEnd = digitsStart + hexDigitCount
        guard value[index] == hexMarker, digitsEnd <= value.endIndex,
              let high = hexValue(value[digitsStart]), let low = hexValue(value[digitsStart + 1])
        else {
            return nil
        }
        return (UInt8(high * hexBase + low), digitsEnd)
    }

    private static func hexValue(_ byte: UInt8) -> Int? {
        guard let digit = Character(Unicode.Scalar(byte)).hexDigitValue else {
            return nil
        }
        return digit
    }
}

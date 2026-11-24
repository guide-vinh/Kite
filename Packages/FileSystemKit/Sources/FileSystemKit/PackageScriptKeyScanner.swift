import Foundation

/// Lists the keys of the top-level `scripts` object of a JSON text in file order, which `JSONSerialization` does
/// not keep. Pure; run only on text `JSONSerialization` accepted, so it does not validate
/// (`PackageScriptsParserTests`).
enum PackageScriptKeyScanner {
    private static let scriptsKey = "scripts"
    private static let quote = UInt8(ascii: "\"")
    private static let backslash = UInt8(ascii: "\\")
    private static let objectOpen = UInt8(ascii: "{")
    private static let objectClose = UInt8(ascii: "}")
    private static let arrayOpen = UInt8(ascii: "[")
    private static let arrayClose = UInt8(ascii: "]")
    private static let comma = UInt8(ascii: ",")
    private static let colon = UInt8(ascii: ":")
    private static let whitespace: Set<UInt8> = [0x20, 0x09, 0x0A, 0x0D]

    /// One open container while scanning.
    private struct Frame {
        let isObject: Bool
        let isScripts: Bool
        var expectsKey: Bool
    }

    /// The raw `scripts` keys, decoded, in file order (duplicates kept; the caller collapses them).
    static func scriptKeys(in data: Data) -> [String] {
        let bytes = [UInt8](data)
        var stack: [Frame] = []
        var keys: [String] = []
        var scriptsValueNext = false
        var index = 0
        while index < bytes.count {
            let byte = bytes[index]
            switch byte {
            case quote:
                let end = stringEnd(in: bytes, from: index)
                if var top = stack.last, top.isObject, top.expectsKey {
                    let key = decodeString(bytes[index ..< end])
                    if top.isScripts, let key {
                        keys.append(key)
                    }
                    scriptsValueNext = stack.count == 1 && key == scriptsKey
                    top.expectsKey = false
                    stack[stack.count - 1] = top
                } else {
                    scriptsValueNext = false
                }
                index = end
                continue
            case objectOpen, arrayOpen:
                stack.append(Frame(isObject: byte == objectOpen, isScripts: scriptsValueNext, expectsKey: true))
                scriptsValueNext = false
            case objectClose, arrayClose:
                _ = stack.popLast()
            case comma:
                if let top = stack.last, top.isObject {
                    stack[stack.count - 1].expectsKey = true
                }
            case colon:
                break
            default:
                if !whitespace.contains(byte) {
                    scriptsValueNext = false
                }
            }
            index += 1
        }
        return keys
    }

    /// The index just past the closing quote of the string that opens at `start`.
    private static func stringEnd(in bytes: [UInt8], from start: Int) -> Int {
        var index = start + 1
        while index < bytes.count {
            if bytes[index] == backslash {
                index += 2
                continue
            }
            if bytes[index] == quote {
                return index + 1
            }
            index += 1
        }
        return bytes.count
    }

    /// A JSON string literal (quotes included) decoded with its escapes.
    private static func decodeString(_ literal: ArraySlice<UInt8>) -> String? {
        // A literal JSONSerialization already accepted as part of the file; nil only for a cut-off literal.
        try? JSONSerialization.jsonObject(with: Data(literal), options: .fragmentsAllowed) as? String
    }
}

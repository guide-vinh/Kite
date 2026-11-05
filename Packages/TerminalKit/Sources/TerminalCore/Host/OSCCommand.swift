import Foundation

/// An OSC payload split into its command number and argument: `Ps ; Pt` with `Ps` decimal (xterm `ctlseqs`).
/// `nil` when the payload does not start with 1 … `maxNumberDigits` ASCII digits followed by `;` or the end.
struct OSCCommand: Sendable, Equatable {
    /// More digits than any OSC number in use (1337); longer numbers are not recognised.
    static let maxNumberDigits = 5
    private static let separator = UInt8(ascii: ";")
    private static let digitZero = UInt8(ascii: "0")
    private static let digitNine = UInt8(ascii: "9")
    private static let decimalBase = 10

    let number: Int
    /// The bytes after the first `;` (empty when there is none).
    let argument: ArraySlice<UInt8>

    init?(payload: [UInt8]) {
        var number = 0
        var index = payload.startIndex
        while index < payload.endIndex, payload[index] != Self.separator {
            let byte = payload[index]
            guard byte >= Self.digitZero, byte <= Self.digitNine, index - payload.startIndex < Self.maxNumberDigits
            else {
                return nil
            }
            number = number * Self.decimalBase + Int(byte - Self.digitZero)
            index += 1
        }
        guard index > payload.startIndex else {
            return nil
        }
        self.number = number
        argument = index < payload.endIndex ? payload[(index + 1)...] : []
    }

    /// The argument decoded as UTF-8, invalid sequences replaced by U+FFFD.
    var text: String {
        String(decoding: argument, as: UTF8.self)
    }

    /// The argument split at every `;`.
    var fields: [ArraySlice<UInt8>] {
        argument.split(separator: Self.separator, omittingEmptySubsequences: false)
    }
}

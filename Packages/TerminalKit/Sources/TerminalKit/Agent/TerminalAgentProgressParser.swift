import CoreKit

/// The `state [; value]` part of OSC 9;4 (after `9;4;`), step 50 A3. Pure. The state is one digit 0…4; the value, when
/// present and not empty, is decimal digits, clamped to 0…100. Anything else (another state, a sign, letters, no
/// state) is `nil`, so the sequence is ignored; fields after the value are ignored, as ConEmu does.
enum TerminalAgentProgressParser {
    private static let separator = UInt8(ascii: ";")
    private static let digitZero = UInt8(ascii: "0")
    private static let digitNine = UInt8(ascii: "9")
    private static let decimalBase = 10
    private static let maxPercent = 100
    /// More digits than any percentage; a longer run is clamped without overflowing.
    private static let maxDigits = 4

    static func parse(_ payload: ArraySlice<UInt8>) -> TerminalAgentProgress? {
        let fields = payload.split(separator: separator, omittingEmptySubsequences: false)
        guard let stateField = fields.first, stateField.count == 1, let state = decimal(stateField) else {
            return nil
        }
        var percent: Int?
        if fields.count > 1, !fields[1].isEmpty {
            guard let value = decimal(fields[1]) else {
                return nil
            }
            percent = min(value, maxPercent)
        }
        switch state {
        case 0: return .remove
        case 1: return .set(percent: percent)
        case 2: return .error(percent: percent)
        case 3: return .indeterminate
        case 4: return .warning(percent: percent)
        default: return nil
        }
    }

    /// The field as a non-negative decimal (digits only), clamped at `maxDigits` digits' worth; `nil` when empty or
    /// not all digits.
    static func decimal(_ field: ArraySlice<UInt8>) -> Int? {
        guard !field.isEmpty, field.allSatisfy({ $0 >= digitZero && $0 <= digitNine }) else {
            return nil
        }
        var value = 0
        for byte in field.prefix(maxDigits) {
            value = value * decimalBase + Int(byte - digitZero)
        }
        return field.count > maxDigits ? Int.max : value
    }
}

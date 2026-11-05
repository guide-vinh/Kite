import TerminalCore
import Testing

/// The 8 modifier sets the brief's key tables cover. `rawValue` is the column index in the literal tables.
enum KeyModifierCase: Int, CaseIterable, Sendable, CustomTestStringConvertible {
    case none, shift, leftAlt, rightAlt, control, shiftAlt, shiftControl, shiftAltControl

    var modifiers: KeyModifiers {
        switch self {
        case .none: []
        case .shift: [.shift]
        case .leftAlt: [.leftOption]
        case .rightAlt: [.rightOption]
        case .control: [.control]
        case .shiftAlt: [.shift, .leftOption]
        case .shiftControl: [.shift, .control]
        case .shiftAltControl: [.shift, .leftOption, .control]
        }
    }

    /// The seven sets that hold at least one modifier.
    static let modified: [KeyModifierCase] = allCases.filter { $0 != .none }

    var testDescription: String {
        "\(self)"
    }
}

import Foundation

/// The modifier keys held for one key event. Left and right Option are separate because Option as Meta is per side
/// (TE-IN-06).
public struct KeyModifiers: OptionSet, Sendable, Hashable {
    public let rawValue: UInt8

    public init(rawValue: UInt8) {
        self.rawValue = rawValue
    }

    public static let shift = KeyModifiers(rawValue: 1 << 0)
    public static let control = KeyModifiers(rawValue: 1 << 1)
    public static let leftOption = KeyModifiers(rawValue: 1 << 2)
    public static let rightOption = KeyModifiers(rawValue: 1 << 3)
    public static let command = KeyModifiers(rawValue: 1 << 4)

    /// Either Option key.
    public static let anyOption: KeyModifiers = [.leftOption, .rightOption]

    /// True when either Option key is held.
    public var hasOption: Bool {
        !isDisjoint(with: .anyOption)
    }
}

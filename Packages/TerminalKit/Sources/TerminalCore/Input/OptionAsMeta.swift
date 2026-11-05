import Foundation

/// Which Option key acts as Meta (sends ESC + key); the other side composes text (TE-IN-06, DECISIONS 2026-11-04 Q3).
public enum OptionAsMeta: String, Sendable, CaseIterable {
    case off, left, right, both

    /// True when the Option keys held in `modifiers` include a side this setting turns into Meta.
    public func isMetaActive(for modifiers: KeyModifiers) -> Bool {
        switch self {
        case .off: false
        case .left: modifiers.contains(.leftOption)
        case .right: modifiers.contains(.rightOption)
        case .both: modifiers.hasOption
        }
    }
}

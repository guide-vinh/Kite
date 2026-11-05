import TerminalCore

/// Which Option key the Kite terminal turns into Meta (sends ESC + key); the other side composes text
/// (TE-IN-06, DECISIONS 2026-11-04 Q3). The App stores it in Settings; TerminalKit maps it to TerminalCore's
/// `OptionAsMeta`, so the App never imports TerminalCore.
public enum KiteOptionAsMeta: String, Codable, Sendable, CaseIterable {
    case off, left, right, both

    /// The same choice as TerminalCore's key-encoding setting.
    var coreValue: OptionAsMeta {
        switch self {
        case .off: .off
        case .left: .left
        case .right: .right
        case .both: .both
        }
    }
}

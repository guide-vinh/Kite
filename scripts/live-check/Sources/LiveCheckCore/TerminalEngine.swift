import Foundation

/// The terminal engine a run forces with `--engine kite|swiftterm` (Supervisor, G1 engine flip). Before every launch
/// of the copy, `terminal.engine` (`V1Labels.engineKey`, the app's `AppSettings.terminalEngine`) is written into the
/// copy's own domain as the app stores it: the JSON-encoded raw value of `TerminalEngineChoice` (`"kite"` or
/// `"swiftTerm"`), then read back; a mismatch refuses the launch. Checks that set the engine themselves use this one
/// instead and put it back to this value afterwards (never delete it).
public enum TerminalEngine: String, Sendable, Equatable, CaseIterable {
    case kite
    case swiftTerm = "swiftterm"

    /// The settings key (`AppSettings.terminalEngine`).
    public static let key = V1Labels.engineKey

    /// The app's `TerminalEngineChoice` raw value.
    public var appValue: String {
        switch self {
        case .kite: "kite"
        case .swiftTerm: "swiftTerm"
        }
    }

    /// The JSON text the app stores (`JSONEncoder` of the raw value).
    public var storedJSON: String {
        "\"\(appValue)\""
    }

    /// Settings > Terminal > "Kite terminal (beta)" is on for this engine.
    public var isKite: Bool {
        self == .kite
    }

    /// The write into the copy's domain.
    public var defaultsEntry: DefaultsEntry {
        DefaultsEntry(key: Self.key, value: .data(Data(storedJSON.utf8)))
    }

    /// The copy's exported settings store exactly this engine.
    public func isStored(in prefs: TerminalPrefs) -> Bool {
        prefs.string(Self.key) == appValue
    }

    /// What the exported settings store under the key, for messages.
    public static func storedText(in prefs: TerminalPrefs) -> String {
        prefs.values[key] ?? "nothing"
    }

    public static func parse(_ value: String) throws -> TerminalEngine {
        guard let engine = TerminalEngine(rawValue: value) else { throw UsageError.badEngine(value) }
        return engine
    }
}

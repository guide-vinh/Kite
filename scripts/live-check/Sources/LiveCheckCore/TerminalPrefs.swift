import Foundation

/// The copy's settings as `defaults export <copy domain> -` prints them: a property list whose Kite values are JSON
/// `Data` (`UserDefaultsSettingsStore`). Read-only; only the copy's own domain is ever read.
public struct TerminalPrefs: Sendable, Equatable {
    /// Each key's JSON text (a non-`Data` value is kept as its description).
    public let values: [String: String]

    public init(values: [String: String]) {
        self.values = values
    }

    /// Parses the exported property list (XML or binary). Unreadable input gives no values.
    public init(exported: Data) {
        let plist = try? PropertyListSerialization.propertyList(from: exported, format: nil)
        // try?: an empty or unreadable export means "nothing stored", which `values` then says.
        var values: [String: String] = [:]
        for (key, value) in plist as? [String: Any] ?? [:] {
            if let data = value as? Data {
                values[key] = String(bytes: data, encoding: .utf8)
            } else {
                values[key] = String(describing: value)
            }
        }
        self.values = values
    }

    /// A JSON number stored under `key`, or `nil`.
    public func number(_ key: String) -> Double? {
        values[key].flatMap { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    /// A JSON string stored under `key` (quotes removed), or `nil`.
    public func string(_ key: String) -> String? {
        guard let text = values[key], let data = text.data(using: .utf8) else { return nil }
        // try?: a value that is not a JSON string is "no string" for the caller.
        return (try? JSONSerialization.jsonObject(with: data, options: .fragmentsAllowed)) as? String
    }

    /// The code font sizes (editor, terminal); an editor size never stored follows the terminal size (the app's own
    /// rule, `AppSettings.editorFontSize`).
    public func codeFontSizes(defaultTerminal: Double) -> (editor: Double, terminal: Double) {
        let terminal = number(TerminalLabels.terminalFontSizeKey) ?? defaultTerminal
        return (number(TerminalLabels.editorFontSizeKey) ?? terminal, terminal)
    }
}

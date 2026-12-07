/// The one key Kite reads of a Claude Code settings file (ADR 2026-12-07 claude-status-line-recorder): `statusLine`.
/// No other key is declared, so nothing else of the file is decoded.
struct StatusLineSettings: Decodable, Sendable, Equatable {
    /// The object's fields as written; `nil` when the file does not set the key.
    let statusLine: [String: StatusLineJSONValue]?

    enum CodingKeys: String, CodingKey, CaseIterable {
        case statusLine
    }

    /// Throws for a `statusLine` that is not an object (also `null`): what Claude Code makes of it is not documented.
    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        statusLine = container.contains(.statusLine)
            ? try container.decode([String: StatusLineJSONValue].self, forKey: .statusLine) : nil
    }
}

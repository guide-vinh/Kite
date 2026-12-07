import Foundation

/// The `--settings` file of a session Kite starts: only `statusLine`, the user's object with its command replaced. The
/// other fields are written only when the user's own object has them, so whether Claude Code replaces or merges the
/// object, each ends up as without Kite.
public struct StatusLineSessionSettings: Encodable, Sendable, Equatable {
    public let statusLine: [String: StatusLineJSONValue]

    /// - Parameter user: the user's status line; `nil` when none is configured (the recorder then prints nothing).
    public init(recorder: URL, records: URL, user: StatusLineConfiguration?) {
        var fields = user?.fields
            ?? [StatusLineConfiguration.typeField: .string(StatusLineConfiguration.commandType)]
        fields[StatusLineConfiguration.commandField] = .string(
            StatusLineCommandText.text(recorder: recorder, records: records, userCommand: user?.command)
        )
        statusLine = fields
    }

    /// The file's content, the same bytes for the same settings (the file is named by them).
    public func data() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(self)
    }
}

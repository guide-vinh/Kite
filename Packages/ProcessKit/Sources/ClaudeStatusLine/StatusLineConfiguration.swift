/// The user's effective status line: the `statusLine` object of the highest settings file that sets it.
public struct StatusLineConfiguration: Sendable, Equatable {
    static let typeField = "type"
    static let commandField = "command"
    static let commandType = "command"

    /// Every field as written, the command among them.
    public let fields: [String: StatusLineJSONValue]
    /// The user's command, run by a shell.
    public let command: String

    /// `nil` unless the object is the documented form: `type` is "command" and `command` a string with text in it.
    init?(fields: [String: StatusLineJSONValue]) {
        guard fields[Self.typeField] == .string(Self.commandType),
              case let .string(command)? = fields[Self.commandField],
              command.contains(where: { !$0.isWhitespace })
        else {
            return nil
        }
        self.fields = fields
        self.command = command
    }
}

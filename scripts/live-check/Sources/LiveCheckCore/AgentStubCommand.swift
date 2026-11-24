import Foundation

/// The command lines a check types into a fixture tab of the copy to use the stubs. ASCII only (`InputGate.type`
/// sends UTF-16 units). The stub is always started by its absolute path, so a user alias or function named `claude`
/// in the PO's shell startup files can never start the real tool; PATH is extended too (item 1 of the brief), and
/// `whichLine` shows what `claude` / `codex` resolve to there.
public enum AgentStubCommand {
    /// The prefix of each `whichLine` output line; the typed line shows `'L2-which:%s\n'`, so it never matches itself.
    public static let whichPrefix = "L2-which:"

    /// `export PATH='<bin>':"$PATH"; hash -r` (hash -r: the shell forgets an earlier lookup of the names).
    public static func exportPath(_ layout: AgentStubLayout) -> String {
        "export PATH='\(layout.bin.path)':\"$PATH\"; hash -r"
    }

    /// Prints `L2-which:<path>` for `claude` and `codex` as the tab's shell resolves them now.
    public static let whichLine = "printf '\(whichPrefix)%s\\n' \"$(command -v claude)\" \"$(command -v codex)\""

    /// `'<bin>/<kind>' --name <name>`, or `nil` when the name is not a safe word or the layout is not usable.
    public static func start(_ kind: AgentStubKind, name: String, layout: AgentStubLayout) -> String? {
        guard AgentStubLayout.isSafeName(name), layout.problem() == nil else { return nil }
        return "'\(layout.script(kind).path)' --name \(name)"
    }

    /// The export line and the start line together (one Return).
    public static func exportAndStart(_ kind: AgentStubKind, name: String, layout: AgentStubLayout) -> String? {
        start(kind, name: name, layout: layout).map { "\(exportPath(layout)); \($0)" }
    }

    /// Whether `line` starts a program inside the stubs' bin folder and nothing else could run first: the line's
    /// last command is a quoted stub path, every other command is the export / hash pair. The gate before typing.
    public static func startsOnlyAStub(_ line: String, layout: AgentStubLayout) -> Bool {
        let commands = line.components(separatedBy: "; ")
        guard let last = commands.last else { return false }
        let prefixOK = commands.dropLast()
            .allSatisfy { $0 == "export PATH='\(layout.bin.path)':\"$PATH\"" || $0 == "hash -r" }
        let stub = AgentStubKind.allCases.contains { last.hasPrefix("'\(layout.script($0).path)' --name ") }
        return prefixOK && stub
    }

    /// The paths printed by `whichLine` in a terminal's text, in order.
    public static func resolvedPaths(in text: String) -> [String] {
        text.split(whereSeparator: \.isNewline).compactMap { line in
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix(whichPrefix) else { return nil }
            return String(trimmed.dropFirst(whichPrefix.count))
        }
    }

    /// A process list row (`ps -o args`) of the stub `kind` running as `name`: its interpreter, then the script, then
    /// `--name <name>`.
    public static func isStubRow(
        _ arguments: String,
        kind: AgentStubKind,
        name: String,
        layout: AgentStubLayout
    ) -> Bool {
        arguments.hasSuffix("\(layout.script(kind).path) --name \(name)")
    }

    /// Any stub row, whatever its kind and name.
    public static func isAnyStubRow(_ arguments: String, layout: AgentStubLayout) -> Bool {
        AgentStubKind.allCases.contains { arguments.contains("\(layout.script($0).path) --name ") }
    }
}

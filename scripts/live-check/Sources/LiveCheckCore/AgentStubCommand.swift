import Foundation

/// The command lines a check types into a fixture tab of the copy to use the stubs. ASCII only (`InputGate.type`
/// sends UTF-16 units). The stub is always started by its absolute path, so a user alias or function named `claude`
/// in the PO's shell startup files can never start the real tool; PATH is extended too (item 1 of the brief), and
/// `whichLine` shows what `claude` / `codex` resolve to there.
public enum AgentStubCommand {
    /// The prefix of each `whichLine` output record. The typed line spells it `L2-%s:` with `which` as an argument,
    /// so the echo of the typed line never contains it, however the terminal wraps the echo.
    public static let whichPrefix = "L2-which:"

    /// The end of each `whichLine` output record. A narrow tab soft-wraps a long path over several visual lines;
    /// the end marker tells `resolvedPaths` where the path stops once the wrapped pieces are joined again.
    public static let whichSuffix = ":L2-end"

    /// `export PATH='<bin>':"$PATH"; hash -r` (hash -r: the shell forgets an earlier lookup of the names).
    public static func exportPath(_ layout: AgentStubLayout) -> String {
        "export PATH='\(layout.bin.path)':\"$PATH\"; hash -r"
    }

    /// Prints `L2-which:<path>` for `claude` and `codex` as the tab's shell resolves them now.
    public static let whichLine =
        "printf 'L2-%s:%s\(whichSuffix)\\n' which \"$(command -v claude)\" which \"$(command -v codex)\""

    /// `'<bin>/<kind>' --name <name>`, then each of `extra` in single quotes (RCRESUME: the options a real session was
    /// started with), or `nil` when the name is not a safe word, an extra word is not `isSafeExtra`, or the layout is
    /// not usable.
    public static func start(
        _ kind: AgentStubKind, name: String, layout: AgentStubLayout, extra: [String] = []
    ) -> String? {
        guard AgentStubLayout.isSafeName(name), extra.allSatisfy(isSafeExtra), layout.problem() == nil else {
            return nil
        }
        return (["'\(layout.script(kind).path)' --name \(name)"] + extra.map { "'\($0)'" }).joined(separator: " ")
    }

    /// Whether `word` can follow the stub's name in single quotes: printable ASCII without `'`, `;` or a backslash.
    public static func isSafeExtra(_ word: String) -> Bool {
        !word.isEmpty && word.unicodeScalars.allSatisfy { scalar in
            scalar.value >= asciiSpace && scalar.value < asciiDelete && !unsafeExtraScalars.contains(scalar)
        }
    }

    private static let asciiSpace: UInt32 = 0x20
    private static let asciiDelete: UInt32 = 0x7F
    private static let unsafeExtraScalars: Set<Unicode.Scalar> = ["'", ";", "\\"]

    /// The export line and the start line together (one Return).
    public static func exportAndStart(
        _ kind: AgentStubKind, name: String, layout: AgentStubLayout, extra: [String] = []
    ) -> String? {
        start(kind, name: name, layout: layout, extra: extra).map { "\(exportPath(layout)); \($0)" }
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

    /// The paths printed by `whichLine` in a terminal's text, in order. The terminal text has a newline at every
    /// visual line end, soft wraps included, so the lines are joined (trailing blanks of each line dropped) and each
    /// record is read from `whichPrefix` to the next `whichSuffix`. A record whose end is not on screen yet is skipped.
    public static func resolvedPaths(in text: String) -> [String] {
        let joined = text.split(whereSeparator: \.isNewline)
            .map { line in String(line.reversed().drop { $0 == " " }.reversed()) }
            .joined()
        var paths: [String] = []
        var rest = Substring(joined)
        while let start = rest.range(of: whichPrefix) {
            let tail = rest[start.upperBound...]
            guard let end = tail.range(of: whichSuffix) else { break }
            paths.append(String(tail[..<end.lowerBound]))
            rest = tail[end.upperBound...]
        }
        return paths
    }

    /// A process list row (`ps -o args`) of the stub `kind` running as `name`: its interpreter, then the script, then
    /// `--name <name>`.
    public static func isStubRow(
        _ arguments: String,
        kind: AgentStubKind,
        name: String,
        layout: AgentStubLayout
    ) -> Bool {
        let row = "\(layout.script(kind).path) --name \(name)"
        return arguments.hasSuffix(row) || arguments.contains(row + " ") // RCRESUME: extra words may follow.
    }

    /// Any stub row, whatever its kind and name.
    public static func isAnyStubRow(_ arguments: String, layout: AgentStubLayout) -> Bool {
        AgentStubKind.allCases.contains { arguments.contains("\(layout.script($0).path) --name ") }
    }
}

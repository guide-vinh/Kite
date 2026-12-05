/// One task a project offers, found by reading its manifest files (never by running them).
public struct ProjectTask: Sendable, Equatable, Hashable, Identifiable, Codable {
    /// Separates the parts of `id`; a control character, so it never occurs in a name `ShellWord` accepts.
    private static let idSeparator = "\u{1F}"

    /// Stable across detections: built from kind, folder and name.
    public let id: String
    public let kind: ProjectTaskKind
    /// The name shown in the list (a Makefile target, a script name, `build` / `test`).
    public let name: String
    /// A Makefile `## text` description, when there is one.
    public let detail: String?
    /// The line typed into the terminal, words already quoted.
    public let commandLine: String
    /// The folder the line runs in, relative to the project root (`""` for the root).
    public let folder: String

    public init(kind: ProjectTaskKind, name: String, detail: String? = nil, commandLine: String, folder: String = "") {
        id = [kind.idComponent, folder, name].joined(separator: Self.idSeparator)
        self.kind = kind
        self.name = name
        self.detail = detail
        self.commandLine = commandLine
        self.folder = folder
    }
}

import Foundation

/// Where the agent stubs live: `<agent folder>/stubs/` with `bin/claude` and `bin/codex` (the scripts, put on PATH in a
/// fixture tab), `interp/claude/bash` and `interp/codex/bash` (ad hoc signed copies of bash that run them) and
/// `control/<name>.cue` (the cue files). A shell script's process is its interpreter (`proc_pidpath` names the
/// interpreter, not the script), so each kind has its own interpreter copy in a folder named after the agent: that is
/// what Kite's agent rule sees, and the reason no other path component may name an agent.
public struct AgentStubLayout: Sendable, Equatable {
    public let root: URL

    public static let binFolder = "bin"
    public static let interpreterFolder = "interp"
    public static let controlFolder = "control"
    public static let interpreterName = "bash"
    public static let cueExtension = "cue"
    /// Characters allowed in every stub path: they go unquoted into a `#!` line and inside single quotes.
    static let safePathCharacters = CharacterSet(
        charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789/._-"
    )
    /// Characters allowed in a session name (it becomes a file name and a shell word).
    static let safeNameCharacters = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789-")

    public init(root: URL) {
        self.root = root.standardizedFileURL
    }

    public init(paths: AgentPaths) {
        self.init(root: paths.agentFolder.appendingPathComponent("stubs", isDirectory: true))
    }

    public var bin: URL {
        root.appendingPathComponent(Self.binFolder, isDirectory: true)
    }

    public var control: URL {
        root.appendingPathComponent(Self.controlFolder, isDirectory: true)
    }

    public func script(_ kind: AgentStubKind) -> URL {
        bin.appendingPathComponent(kind.program, isDirectory: false)
    }

    public func interpreter(_ kind: AgentStubKind) -> URL {
        root.appendingPathComponent(Self.interpreterFolder, isDirectory: true)
            .appendingPathComponent(kind.program, isDirectory: true)
            .appendingPathComponent(Self.interpreterName, isDirectory: false)
    }

    public func cueFile(name: String) -> URL {
        control.appendingPathComponent("\(name).\(Self.cueExtension)", isDirectory: false)
    }

    /// Why the layout cannot be used, or `nil`: a path with a space, quote or other unsafe character, a `#!` line
    /// over `Limits.stubShebangMaxLength`, or a component of the root that names an agent (both stubs would read as
    /// that agent).
    public func problem() -> String? {
        let paths = AgentStubKind.allCases.flatMap { [script($0).path, interpreter($0).path] } + [control.path]
        if let unsafe = paths.first(where: { !Self.isSafe($0) }) {
            return "stub path has an unsafe character: \(unsafe)"
        }
        if let long = AgentStubKind.allCases
            .first(where: { interpreter($0).path.utf8.count > Limits.stubShebangMaxLength })
        {
            return "stub interpreter path is over \(Limits.stubShebangMaxLength) bytes: \(interpreter(long).path)"
        }
        if !Self.agents(namedBy: root.path).isEmpty {
            return "the stubs folder's path names an agent (\(root.path)); the agent rule would match every stub"
        }
        return nil
    }

    /// The agents a resolved executable path names, by Kite's rule (`AgentExecutableRule`): a path component equal
    /// to the agent's program name, ignoring case.
    public static func agents(namedBy path: String) -> Set<AgentStubKind> {
        var found: Set<AgentStubKind> = []
        for part in path.split(separator: "/") {
            for kind in AgentStubKind.allCases where part.caseInsensitiveCompare(kind.program) == .orderedSame {
                found.insert(kind)
            }
        }
        return found
    }

    public static func isSafe(_ path: String) -> Bool {
        !path.isEmpty && path.unicodeScalars.allSatisfy { safePathCharacters.contains($0) }
    }

    public static func isSafeName(_ name: String) -> Bool {
        !name.isEmpty && name.count <= Limits.stubNameMaxLength
            && name.unicodeScalars.allSatisfy { safeNameCharacters.contains($0) }
    }
}

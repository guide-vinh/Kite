import Foundation

/// The two AI tools the harness stands in for with a stub (brief LC2-p1): never the real `claude` or `codex`. Each
/// kind names the program word the user types, the agent rule's path component (Kite's `AgentExecutableRule`: a
/// resolved executable path with a component equal to `claude` / `codex`, ignoring case), and the texts the stub
/// prints. The texts are plausible, say "stub" plainly, and carry no account or model detail.
public enum AgentStubKind: String, CaseIterable, Sendable {
    case claude
    case codex

    /// The program name on PATH, the stub script's file name and the interpreter folder's name.
    public var program: String {
        rawValue
    }

    /// The first banner line; checks wait for it in the terminal text.
    public var bannerMarker: String {
        switch self {
        case .claude: "Claude Code (Kite live-check stub, not the real tool)"
        case .codex: "OpenAI Codex (Kite live-check stub, not the real tool)"
        }
    }

    /// The banner the stub prints at start. Claude's shows a tool line with "⎿" (43.1's join is judged on it) and the
    /// "? for shortcuts" hint `V1ClaudeScreen` knows; no line names a trust question.
    public var banner: [String] {
        switch self {
        case .claude:
            ["✻ " + bannerMarker, "⏺ Read(README.md)", "  ⎿  Read 1 line", "> ", "  ? for shortcuts"]
        case .codex:
            [">_ " + bannerMarker, "› "]
        }
    }

    /// The title glyph while the stub "works" (Kite's `AgentTitle`: Claude's ◐, a braille spinner for Codex).
    public var busyGlyph: String {
        switch self {
        case .claude: "◐"
        case .codex: "⠋"
        }
    }

    /// The title glyph while it is idle: Claude's ✳; Codex has none (its title is the name alone).
    public var idleGlyph: String? {
        switch self {
        case .claude: "✳"
        case .codex: nil
        }
    }

    /// The menu bar's agent name for this kind (`MenuBar.xcstrings` `menuBar.agent.claude` / `menuBar.agent.codex`).
    public var menuBarName: String {
        switch self {
        case .claude: "Claude Code"
        case .codex: "Codex"
        }
    }

    /// The rail tile value part while it runs (`ProjectRail.xcstrings` `projectRail.accessibility.claude` /
    /// `projectRail.accessibility.codex`).
    public var railRunningPart: String {
        switch self {
        case .claude: "Claude running"
        case .codex: "Codex running"
        }
    }

    /// The terminal title the stub sets for `name` while busy or idle.
    public func title(name: String, busy: Bool) -> String {
        if busy {
            return "\(busyGlyph) \(name)"
        }
        return idleGlyph.map { "\($0) \(name)" } ?? name
    }
}

import CoreKit
import Foundation

/// The text of a handoff file (G9): Markdown the coordinator reads, with fixed English field names (a format, like
/// the typed `claude` line, not UI text). Facts Kite already has, and the user's note; never terminal output, message
/// text, environment variables or file contents. Every path is written as a JSON string (`quoted`), so a name with
/// quotes, a newline or a control character cannot break the list. Pure (`HubHandoffDocumentTests`).
enum HubHandoffDocument {
    static let title = "# Kite handoff"
    static let changesHeading = "## Changed files in this session"
    static let noteHeading = "## Note"

    /// The whole file. `note` is trimmed; an empty one leaves its section out.
    static func text(
        session: HubHandoffSession, changes: HubHandoffChanges, note: String, created: Date
    ) -> String {
        var lines = [title, ""]
        lines += facts(session, created: created).map { "- \($0)" }
        lines += changesSection(changes)
        let trimmed = note.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            lines += ["", noteHeading, "", trimmed]
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// The field lines, unknown facts left out.
    private static func facts(_ session: HubHandoffSession, created: Date) -> [String] {
        var facts = [
            "Created: \(created.formatted(.iso8601))",
            "Project: \(quoted(folderPath(session.project)))",
        ]
        facts.append("Branch: \(session.branch.map(quoted) ?? "none (not a git repository)")")
        facts.append("Agent: \(agentName(session.agent))")
        if let id = session.resumeID {
            facts.append("Resume id: \(id)")
        }
        facts.append("State: \(stateName(session.state))")
        if case let .needsYou(reason?) = session.state {
            facts.append("Waiting for: \(reasonName(reason))")
        }
        if let percent = session.contextPercent {
            facts.append("Context: \(percent)%")
        }
        return facts
    }

    private static func changesSection(_ changes: HubHandoffChanges) -> [String] {
        switch changes {
        case .notTracked, .loading:
            return []
        case .unreadable:
            return ["", changesHeading, "", "Kite could not read the list."]
        case let .listed(list) where list.isEmpty:
            return ["", changesHeading, "", "None."]
        case let .listed(list):
            let shown = list.prefix(Limits.hubHandoffListedFiles).map { "- \(changeLine($0))" }
            let more = list.count - shown.count
            return ["", changesHeading, ""] + shown + (more > 0 ? ["- … and \(more) more"] : [])
        }
    }

    /// `M "Sources/a.swift"`, `R "old" -> "new"`.
    static func changeLine(_ change: GitSessionChange) -> String {
        let path = quoted(change.path.displayString)
        guard let original = change.originalPath else {
            return "\(letter(change.kind)) \(path)"
        }
        return "\(letter(change.kind)) \(quoted(original.displayString)) -> \(path)"
    }

    /// `text` as a JSON string: in double quotes, with `"`, `\` and every control character escaped.
    static func quoted(_ text: String) -> String {
        var result = "\""
        for scalar in text.unicodeScalars {
            switch scalar {
            case "\"": result += "\\\""
            case "\\": result += "\\\\"
            case "\n": result += "\\n"
            case "\r": result += "\\r"
            case "\t": result += "\\t"
            default:
                if scalar.properties.generalCategory == .control {
                    result += String(format: "\\u%04X", scalar.value)
                } else {
                    result.unicodeScalars.append(scalar)
                }
            }
        }
        return result + "\""
    }

    /// The folder's path without a trailing `/` (the root stays `/`).
    static func folderPath(_ url: URL) -> String {
        let path = url.path(percentEncoded: false)
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }

    private static func letter(_ kind: GitSessionChangeKind) -> String {
        switch kind {
        case .added: "A"
        case .modified: "M"
        case .deleted: "D"
        case .renamed: "R"
        case .copied: "C"
        case .typeChanged: "T"
        }
    }

    private static func agentName(_ agent: TerminalAgentKind) -> String {
        switch agent {
        case .claude: "Claude Code"
        case .codex: "Codex"
        }
    }

    private static func stateName(_ state: MenuBarSessionState) -> String {
        switch state {
        case .working: "Working"
        case .needsYou: "Needs you"
        case .idle: "Idle"
        case .error: "Error"
        }
    }

    private static func reasonName(_ reason: AgentWaitReason) -> String {
        switch reason {
        case .permission: "permission"
        case .input: "input"
        case .dialog: "dialog"
        case .other: "other"
        }
    }
}

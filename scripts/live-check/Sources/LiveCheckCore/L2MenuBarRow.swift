import Foundation

/// One menu bar session row as its VoiceOver label reads (`MenuBarRowAccessibility.label`), e.g. "Claude Code in
/// ahead, beta, Needs you, now, branch main"; context, model and activity parts sit between the time and the branch
/// when known. Pure; built from the panel's row buttons in the order shown.
public struct L2MenuBarRow: Sendable, Equatable {
    public let agent: String
    public let project: String
    public let name: String
    /// "Working", "Working, 40%", "Needs you", "Idle" or "Error".
    public let state: String
    /// The time part, when the label has one ("now", "4 min" …).
    public let time: String?
    /// The branch after "branch ", when the label ends with it.
    public let branch: String?
    /// The parts between the time and the branch (context, model, activity), as they are.
    public let details: [String]

    public init(
        agent: String, project: String, name: String, state: String, time: String?, branch: String?,
        details: [String] = []
    ) {
        self.agent = agent
        self.project = project
        self.name = name
        self.state = state
        self.time = time
        self.branch = branch
        self.details = details
    }

    /// The row a label describes, or `nil` when it is not a session row (a header, the footer's buttons). `agents` are
    /// the menu bar's agent names (`AgentStubKind.menuBarName`).
    public init?(label: String?, agents: [String] = AgentStubKind.allCases.map(\.menuBarName)) {
        guard let label else { return nil }
        var parts = label.components(separatedBy: L2MenuBarLabels.partSeparator)
        guard parts.count >= 3, let lead = Self.lead(parts[0], agents: agents) else { return nil }
        let name = parts[1]
        var state = parts[2]
        parts.removeFirst(3)
        if state == L2MenuBarLabels.working, let next = parts.first, next.hasSuffix("%") {
            state += L2MenuBarLabels.partSeparator + next
            parts.removeFirst()
        }
        let time = parts.first.flatMap { L2MenuBarLabels.isDuration($0) ? $0 : nil }
        if time != nil {
            parts.removeFirst()
        }
        var branch: String?
        if let last = parts.last, last.hasPrefix(L2MenuBarLabels.branchPrefix) {
            branch = String(last.dropFirst(L2MenuBarLabels.branchPrefix.count))
            parts.removeLast()
        }
        self.init(
            agent: lead.agent, project: lead.project, name: name, state: state, time: time, branch: branch,
            details: parts
        )
    }

    /// "Claude Code in ahead" → ("Claude Code", "ahead").
    private static func lead(_ text: String, agents: [String]) -> (agent: String, project: String)? {
        for agent in agents {
            let prefix = agent + L2MenuBarLabels.rowAgentJoiner
            if text.hasPrefix(prefix), text.count > prefix.count {
                return (agent, String(text.dropFirst(prefix.count)))
            }
        }
        return nil
    }

    /// Whether the state reads "needs the user" (Needs you or Error): those rows sort first (FR-TERM-84).
    public var needsUser: Bool {
        state == L2MenuBarLabels.needsYou || state == L2MenuBarLabels.error
    }

    /// "beta (ahead): Needs you, now" for evidence texts.
    public var summary: String {
        "\(name) (\(agent) in \(project)): \(state)" + (time.map { ", \($0)" } ?? "")
    }
}

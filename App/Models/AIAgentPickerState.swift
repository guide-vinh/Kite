import CoreKit

/// What the sparkle and its agent menu show (step 50 A2, `TerminalTabsViewModel+AgentPicker`): which agents the login
/// shell can run and the agent selection as last read from Settings. Written only when a value changes.
struct AIAgentPickerState: Sendable, Equatable {
    /// The login shell's answer per agent with a tool (Claude Code, Codex); an agent not asked yet is missing.
    var availability: [AIAgentChoice: AIToolAvailability] = [:]
    /// The Settings values as last read; `nil` before the first read (the defaults apply).
    var selection: AIAgentSelection?
}

import Foundation

/// What a rail tile's Accessibility value says (`ProjectRailAccessibility.value`: the parts that apply, joined by
/// ", "), e.g. "current project, terminal running, a terminal needs you".
public struct V1RailTileState: Sendable, Equatable {
    public let isCurrent: Bool
    /// The tile's attention mark: `.needsYou` after a bell in a project not shown (step 50 A3), `nil` when none.
    public let attention: AttentionMark?
    public let isClaudeRunning: Bool

    public init(value: String?) {
        let parts = (value ?? "").components(separatedBy: ", ").map { $0.trimmingCharacters(in: .whitespaces) }
        isCurrent = parts.first == V1Labels.currentProject
        attention = AttentionMark.tile(parts: parts)
        isClaudeRunning = parts.contains(V1Labels.claudeRunning)
    }

    /// Any attention mark shows (needs you or a bell mark alone).
    public var hasAttentionMark: Bool {
        attention != nil
    }
}

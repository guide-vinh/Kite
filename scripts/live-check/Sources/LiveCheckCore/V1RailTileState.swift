import Foundation

/// What a rail tile's Accessibility value says (`ProjectRailAccessibility.value`: the parts that apply, joined by
/// ", "), e.g. "current project, terminal running, terminal bell rang".
public struct V1RailTileState: Sendable, Equatable {
    public let isCurrent: Bool
    public let hasBellMark: Bool
    public let isClaudeRunning: Bool

    public init(value: String?) {
        let parts = (value ?? "").components(separatedBy: ", ").map { $0.trimmingCharacters(in: .whitespaces) }
        isCurrent = parts.first == V1Labels.currentProject
        hasBellMark = parts.contains(V1Labels.bellRang)
        isClaudeRunning = parts.contains(V1Labels.claudeRunning)
    }
}

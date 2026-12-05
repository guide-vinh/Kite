/// How serious a compiler or linter problem is. `fatal error` maps to `.error`, `remark` to `.note`.
public enum BuildProblemSeverity: String, Sendable, Equatable, Hashable, CaseIterable, Codable {
    case error
    case warning
    case note
}

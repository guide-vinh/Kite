/// How a diff is laid out (`AppSettings.diffViewStyle`).
public enum DiffViewStyle: String, Sendable, Equatable, Codable, CaseIterable {
    case unified
    case split
}

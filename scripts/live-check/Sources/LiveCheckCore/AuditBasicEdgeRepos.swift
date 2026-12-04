import Foundation

/// AB.git's edge repositories and the texts each must show once opened with the Changes list (English labels: the
/// branch line in `Workspace` / `Git` string tables, the not-a-repository notice `git.notARepository.title`). Each
/// expectation is checked against the window's AX texts, so an edge repository records facts instead of nothing.
public struct AuditBasicEdgeRepo: Sendable, Equatable {
    public let name: String
    /// Texts of which one must appear (as a substring of a window text) per entry.
    public let expected: [String]
    /// A git repository shows the commit field; a plain folder shows the notice instead.
    public let isRepository: Bool

    public init(name: String, expected: [String], isRepository: Bool = true) {
        self.name = name
        self.expected = expected
        self.isRepository = isRepository
    }

    /// The expected texts not found in `texts`.
    public func missing(in texts: [String]) -> [String] {
        expected.filter { wanted in !texts.contains { $0.contains(wanted) } }
    }

    public static let noCommit = AuditBasicEdgeRepo(name: "ab-nocommit", expected: ["No commits yet"])
    public static let detached = AuditBasicEdgeRepo(name: "ab-detached", expected: ["Detached at "])
    public static let merge = AuditBasicEdgeRepo(
        name: "ab-merge", expected: ["Merging", "Resolve 1 conflict first.", "f.txt, Conflicted"]
    )
    public static let plain = AuditBasicEdgeRepo(
        name: "ab-plain", expected: ["Not a git repository"], isRepository: false
    )
    public static let all = [noCommit, detached, merge, plain]
}

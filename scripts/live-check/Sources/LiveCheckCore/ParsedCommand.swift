import Foundation

/// A validated command line.
public struct ParsedCommand: Sendable, Equatable {
    public let subcommand: Subcommand
    public let app: String?
    public let root: String?
    public let lockOwner: String?
    /// `nil` = every check of the catalog.
    public let checks: [String]?
    public let evidence: String?
    public let appearance: Appearance

    public init(
        subcommand: Subcommand,
        app: String? = nil,
        root: String? = nil,
        lockOwner: String? = nil,
        checks: [String]? = nil,
        evidence: String? = nil,
        appearance: Appearance = .light
    ) {
        self.subcommand = subcommand
        self.app = app
        self.root = root
        self.lockOwner = lockOwner
        self.checks = checks
        self.evidence = evidence
        self.appearance = appearance
    }
}

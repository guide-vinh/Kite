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
    /// `run`: the round whose evidence folder holds the run (`build/evidence/<round>/<stamp>/`) when `--evidence` is
    /// not given.
    public let round: String
    public let appearance: Appearance
    /// `run`, `dry-run`: the terminal engine forced in the copy's domain before every launch (`--engine`); `nil` =
    /// not forced (each check sets its own).
    public let engine: TerminalEngine?
    /// `run`: focus-safe (default) or classic (`--mode`, brief LC4).
    public let mode: RunMode
    /// `explore`, `ax-smoke`: the owner text of its lock.
    public let owner: String?
    /// `explore`: fixture paths (relative to the fixtures folder, validated) the copy opens at launch, in order.
    public let opens: [String]
    /// `explore`: values written into the copy's preferences domain before the launch, in order.
    public let defaults: [DefaultsEntry]
    /// `explore`: the dump file (default `<agent folder>/explore-<stamp>.txt`).
    public let out: String?
    /// `ax-smoke`: how many fresh launches (`--launches`, default `Limits.axSmokeLaunches`).
    public let launches: Int

    public init(
        subcommand: Subcommand,
        app: String? = nil,
        root: String? = nil,
        lockOwner: String? = nil,
        checks: [String]? = nil,
        evidence: String? = nil,
        round: String = EvidenceRound.current,
        appearance: Appearance = .light,
        engine: TerminalEngine? = nil,
        mode: RunMode = .focusSafe,
        owner: String? = nil,
        opens: [String] = [],
        defaults: [DefaultsEntry] = [],
        out: String? = nil,
        launches: Int = Limits.axSmokeLaunches
    ) {
        self.subcommand = subcommand
        self.app = app
        self.root = root
        self.lockOwner = lockOwner
        self.checks = checks
        self.evidence = evidence
        self.round = round
        self.appearance = appearance
        self.engine = engine
        self.mode = mode
        self.owner = owner
        self.opens = opens
        self.defaults = defaults
        self.out = out
        self.launches = launches
    }
}

import Foundation

/// The subcommands of `kite-live-check`.
public enum Subcommand: String, Sendable, CaseIterable {
    case prepare
    case fixtures
    case guardSelftest = "guard-selftest"
    case dryRun = "dry-run"
    case cleanup
    case run
    case explore
    case axSmoke = "ax-smoke"
    case help

    /// Options this subcommand accepts (`--help` is accepted everywhere).
    public var allowedOptions: Set<String> {
        switch self {
        case .prepare: ["--app", "--root"]
        case .dryRun: ["--app", "--root", "--engine"]
        case .fixtures, .cleanup: ["--root"]
        case .guardSelftest, .help: []
        case .run: ["--app", "--root", "--lock-owner", "--checks", "--evidence", "--round", "--appearance", "--engine",
                    "--mode"]
        case .explore: ["--app", "--root", "--owner", "--open", "--default", "--out"]
        case .axSmoke: ["--app", "--root", "--owner", "--launches"]
        }
    }

    public var requiredOptions: [String] {
        switch self {
        case .prepare, .dryRun: ["--app"]
        case .run: ["--app", "--lock-owner"]
        case .explore, .axSmoke: ["--app", "--owner"]
        case .fixtures, .cleanup, .guardSelftest, .help: []
        }
    }

    /// Options that may be given more than once (their values are kept in order).
    public var repeatableOptions: Set<String> {
        self == .explore ? ["--open", "--default"] : []
    }
}

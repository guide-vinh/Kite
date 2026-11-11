import Foundation

/// The subcommands of `kite-live-check`.
public enum Subcommand: String, Sendable, CaseIterable {
    case prepare
    case fixtures
    case guardSelftest = "guard-selftest"
    case dryRun = "dry-run"
    case cleanup
    case run
    case help

    /// Options this subcommand accepts (`--help` is accepted everywhere).
    public var allowedOptions: Set<String> {
        switch self {
        case .prepare, .dryRun: ["--app", "--root"]
        case .fixtures, .cleanup: ["--root"]
        case .guardSelftest, .help: []
        case .run: ["--app", "--root", "--lock-owner", "--checks", "--evidence", "--appearance"]
        }
    }

    public var requiredOptions: [String] {
        switch self {
        case .prepare, .dryRun: ["--app"]
        case .run: ["--app", "--lock-owner"]
        case .fixtures, .cleanup, .guardSelftest, .help: []
        }
    }
}

import Foundation

/// HARNESSSTUCK (ADR 2026-12-11-hosted-focus-loss-costs-one-row): proof that the run is on a GitHub-hosted runner with
/// the hosted live-check flag set (`flagVariable=1`, exported only by `scripts/live-check/hosted-pointer.sh`, which
/// itself refuses outside GitHub Actions). Only `detect(environment:)` makes one (the initializer is private), so every
/// activation that takes a `HostedRunner` (`FocusRegainer.reactivateHosted`) can never run on a person's Mac, where
/// the copy is not activated (TESTFOCUS, ADR 2026-12-09-tests-never-take-the-front).
public struct HostedRunner: Sendable, Equatable {
    /// Set to 1 by hosted-pointer.sh only.
    public static let flagVariable = "KITE_LIVE_CHECK_HOSTED"
    static let runnerVariable = "RUNNER_ENVIRONMENT"
    static let runnerValue = "github-hosted"
    static let actionsVariable = "GITHUB_ACTIONS"
    static let actionsValue = "true"
    static let flagValue = "1"

    private init() {}

    /// A value only when all three hold: a GitHub-hosted runner, inside GitHub Actions, and the flag set.
    public static func detect(environment: [String: String]) -> HostedRunner? {
        guard environment[runnerVariable] == runnerValue,
              environment[actionsVariable] == actionsValue,
              environment[flagVariable] == flagValue
        else { return nil }
        return HostedRunner()
    }
}

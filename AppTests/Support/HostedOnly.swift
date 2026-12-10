import AppKit
import Foundation
import Testing

/// TESTFOCUS (ADR 2026-12-09-tests-never-take-the-front): the test host is an accessory app that is never activated
/// (`AppActivator.keepTestHostInBackground`), so `make test` on the person's Mac never takes the front from their apps.
/// A test that truly needs the active app or a really key window carries `.hostedOnly`: it is skipped where
/// `KITE_RUN_HOSTED_ONLY_TESTS` is unset, with the visible note below (the gate counts and names those skips), and
/// runs where it is set: the gate on a GitHub-hosted runner (scripts/gate.sh sets it there), which has no person at
/// the screen. There the test calls `HostedOnly.activateHost()` first. Nothing is dropped: the same tests run there.
enum HostedOnly {
    static let runVariable = "KITE_RUN_HOSTED_ONLY_TESTS"
    static let isEnabled = ProcessInfo.processInfo.environment[runVariable] == "1"
    static let skipComment: Comment = "hosted only: needs the active app; runs where KITE_RUN_HOSTED_ONLY_TESTS=1"

    /// Makes the test host the active app; only ever reached in a hosted-only test, so only on the hosted runner.
    @MainActor
    static func activateHost() {
        precondition(isEnabled, "HostedOnly.activateHost() outside a hosted-only run")
        NSApp.activate()
    }
}

extension Trait where Self == ConditionTrait {
    /// Enabled only where `KITE_RUN_HOSTED_ONLY_TESTS=1` (the hosted gate); skipped with a note everywhere else.
    static var hostedOnly: Self {
        .enabled(if: HostedOnly.isEnabled, HostedOnly.skipComment)
    }
}

import AppKit

/// The one place Kite makes itself the active app (`NSApp.activate()`; guarded by `scripts/check-app-sources.py`,
/// AppActivation). In the test host (`LaunchEnvironment.underTestKey`) it does nothing: hosted tests that reach a quit
/// question or a notification click called `NSApp.activate()` from the Debug test host, whose bundle id is Kite's, and
/// took the front from whatever app the person (or the live check's copy) was using (AUDIT3, 2026-12-04 22:31:09 and
/// 22:33:23: SETFRONT pid 668, a DerivedData `Kite.app` running `make test`). Nor does the live-check copy launched
/// for a background run (Debug only, `LiveCheckHookPolicy.isBackgroundCopy`).
enum AppActivator {
    /// Activates Kite unless `environment` marks the test host. Returns whether it activated.
    @MainActor
    @discardableResult
    static func activate(
        environment: [String: String] = ProcessInfo.processInfo.environment,
        arguments: [String] = ProcessInfo.processInfo.arguments, bundleID: String? = Bundle.main.bundleIdentifier
    ) -> Bool {
        guard !isTestHost(environment) else {
            return false
        }
        #if DEBUG
            guard !LiveCheckHookPolicy.isBackgroundCopy(bundleID: bundleID ?? "", arguments: arguments) else {
                return false
            }
        #endif
        NSApp.activate()
        return true
    }

    /// TESTFOCUS: in the test host only, before launch finishes, makes Kite an accessory app (no Dock icon, no menu
    /// bar, not activated by its launch), so `make test` never takes the front from the person's apps; a test that
    /// needs the active app is hosted-only (`AppTests/Support/HostedOnly.swift`) and activates it there. Returns
    /// whether the test host is an accessory app afterwards (`setActivationPolicy` may report false when the policy is
    /// already set).
    @MainActor
    @discardableResult
    static func keepTestHostInBackground(
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) -> Bool {
        guard isTestHost(environment) else {
            return false
        }
        NSApp.setActivationPolicy(.accessory)
        return NSApp.activationPolicy() == .accessory
    }

    static func isTestHost(_ environment: [String: String]) -> Bool {
        environment[LaunchEnvironment.underTestKey] == LaunchEnvironment.enabledValue
    }
}

#if DEBUG
    import Foundation

    /// SPARKLEINSTALL (ADR 2026-12-05 local-feed-for-the-copy): the live-check copy's login shell when Launch Services
    /// started it. Sparkle relaunches an installed update through Launch Services, which always sets `SHELL` to the
    /// account's shell and drops the harness's variables; only the bundle's `LSEnvironment` reaches the app. So the
    /// harness names its fixture shell in `variable` there, and the copy (Debug builds only, the copy's bundle id only)
    /// takes it as `SHELL`. Kite itself never reads it. Pure, so tests pin it.
    enum LiveCheckShellPolicy {
        static let variable = "KITE_LIVE_CHECK_SHELL"
        static let shellVariable = "SHELL"

        /// `environment` with `SHELL` set to `variable`'s value in the copy when it is set; unchanged otherwise.
        static func environment(_ environment: [String: String], bundleID: String) -> [String: String] {
            guard LiveCheckHookPolicy.isCopy(bundleID: bundleID), let shell = environment[variable],
                  !shell.isEmpty
            else {
                return environment
            }
            var adjusted = environment
            adjusted[shellVariable] = shell
            return adjusted
        }
    }
#endif

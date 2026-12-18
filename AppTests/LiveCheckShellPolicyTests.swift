#if DEBUG
    import Foundation
    @testable import Kite
    import Testing

    /// SPARKLEINSTALL: only the live-check copy takes its fixture shell from `KITE_LIVE_CHECK_SHELL` (its
    /// `LSEnvironment`, which survives Sparkle's relaunch through Launch Services where `SHELL` does not).
    struct LiveCheckShellPolicyTests {
        private static let copy = "com.kite.app.agentcheck"

        @Test func theCopyTakesTheFixtureShellAsShell() {
            let environment = ["SHELL": "/bin/zsh", "KITE_LIVE_CHECK_SHELL": "/agent/stubs/shell/zsh", "HOME": "/h"]
            let adjusted = LiveCheckShellPolicy.environment(environment, bundleID: Self.copy)
            #expect(adjusted["SHELL"] == "/agent/stubs/shell/zsh")
            #expect(adjusted["HOME"] == "/h")
        }

        @Test func kiteItselfNeverReadsTheVariable() {
            let environment = ["SHELL": "/bin/zsh", "KITE_LIVE_CHECK_SHELL": "/agent/stubs/shell/zsh"]
            #expect(LiveCheckShellPolicy.environment(environment, bundleID: "com.kite.app") == environment)
        }

        @Test func withoutTheVariableNothingChanges() {
            let environment = ["SHELL": "/bin/zsh"]
            #expect(LiveCheckShellPolicy.environment(environment, bundleID: Self.copy) == environment)
            let empty = ["SHELL": "/bin/zsh", "KITE_LIVE_CHECK_SHELL": ""]
            #expect(LiveCheckShellPolicy.environment(empty, bundleID: Self.copy) == empty)
        }
    }
#endif

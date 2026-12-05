import Foundation

/// When the harness launches the copy with its live-check hook (`CopyHook.launchArgument`): always in background mode
/// (keys and commands go through it), and in classic mode only on a throwaway GitHub-hosted runner, where nobody's Mac
/// is touched and the update relaunch (`updateRelaunch` hook command: Sparkle's relaunch path, ATTENTION C6) has no
/// other route. The hook only listens; in classic mode keys and clicks still go the classic way. Pure.
public enum CopyHookPolicy {
    public static func usesHook(mode: RunMode, environment: [String: String]) -> Bool {
        mode == .background || isGitHubHosted(environment)
    }

    /// A GitHub-hosted Actions runner (its only screen is nobody's).
    public static func isGitHubHosted(_ environment: [String: String]) -> Bool {
        environment["RUNNER_ENVIRONMENT"] == "github-hosted" && environment["GITHUB_ACTIONS"] == "true"
    }
}

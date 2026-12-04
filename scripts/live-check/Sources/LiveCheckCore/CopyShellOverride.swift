import Foundation

/// HOSTEDPTR: the login shell the copy is launched with when the harness's own environment names one in `variable`
/// (scripts/live-check/hosted-pointer.sh on a hosted runner, whose account shell is bash 3.2 while a Mac's default is
/// zsh). Apps launched through LaunchServices get SHELL from the account record, so `launchctl setenv` does not reach
/// them; the launch configuration's environment does. Without the variable nothing changes. A launch that sets SHELL
/// itself (the update-relaunch fixture's wrapper) keeps its own.
public enum CopyShellOverride {
    public static let variable = "KITE_LIVE_CHECK_COPY_SHELL"

    /// `launchEnvironment` plus SHELL from `harnessEnvironment[variable]` when that is an absolute path to an
    /// executable file and `launchEnvironment` has no SHELL.
    public static func apply(
        to launchEnvironment: [String: String],
        harnessEnvironment: [String: String],
        isExecutable: (String) -> Bool = { FileManager.default.isExecutableFile(atPath: $0) }
    ) -> [String: String] {
        guard launchEnvironment["SHELL"] == nil, let shell = harnessEnvironment[variable],
              (shell as NSString).isAbsolutePath, isExecutable(shell)
        else { return launchEnvironment }
        var environment = launchEnvironment
        environment["SHELL"] = shell
        return environment
    }
}

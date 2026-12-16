import Foundation

/// AR.relaunch / UW.wait (AUTORESUME, UPDATEWAIT): the files and lines the update-relaunch checks use. Pure.
///
/// The copy is launched with `SHELL` set to `shellWrapper` (Kite takes `$SHELL` first and starts it from a clean
/// environment, so the wrapper itself points zsh at `zshFolder`: `ZDOTDIR`, or `KITE_USER_ZDOTDIR` under Kite's shell
/// integration). The folder's startup files put ONLY the stubs' bin folder and the system folders on `PATH` (so a bare
/// `claude`, as Kite's Resume types it, can only be the stub) and set `CLAUDE_CONFIG_DIR` to `claudeConfig`, where the
/// check writes each stub's pid file (`sessions/<pid>.json`, the form Claude Code writes and Kite reads for the
/// session id). Everything lives under the stubs folder, which the final cleanup removes.
public struct UpdateRelaunchFixture: Sendable, Equatable {
    public let layout: AgentStubLayout

    public init(layout: AgentStubLayout) {
        self.layout = layout
    }

    /// The system folders after the stubs' bin folder (no user or package-manager folder: the real tools live there).
    public static let systemPath = ["/usr/bin", "/bin", "/usr/sbin", "/sbin"]
    public static let zshFiles = [".zshenv", ".zprofile", ".zshrc"]
    /// The Claude Code option Kite's Resume types (`AgentResumeLine`).
    public static let resumeOption = "--resume"

    public var zshFolder: URL {
        layout.root.appending(path: "zdotdir", directoryHint: .isDirectory)
    }

    public var claudeConfig: URL {
        layout.root.appending(path: "claude-config", directoryHint: .isDirectory)
    }

    public var sessionsFolder: URL {
        claudeConfig.appending(path: "sessions", directoryHint: .isDirectory)
    }

    /// The login shell the copy uses: named `zsh` (Kite's shell integration and tool probe go by the name).
    public var shellWrapper: URL {
        layout.root.appending(path: "shell", directoryHint: .isDirectory).appending(path: "zsh")
    }

    /// The copy's launch environment for these checks.
    public var launchEnvironment: [String: String] {
        ["SHELL": shellWrapper.path]
    }

    /// The wrapper's text: the fixture folder as the user's ZDOTDIR, then the real zsh at `zsh` as a login shell (Kite
    /// marks a login shell by its argv[0], which a script cannot pass on).
    public func shellWrapperText(zsh: String) -> String {
        """
        #!/bin/sh
        # Kite live-check fixture shell (AR.relaunch, UW.wait): zsh with the fixture's startup files.
        if [ -n "${ZDOTDIR:-}" ]; then
            KITE_USER_ZDOTDIR='\(zshFolder.path)'
            export KITE_USER_ZDOTDIR
        else
            ZDOTDIR='\(zshFolder.path)'
            export ZDOTDIR
        fi
        exec '\(zsh)' -l "$@"

        """
    }

    /// `PATH` as the fixture's startup files set it.
    public var path: String {
        ([layout.bin.path] + Self.systemPath).joined(separator: ":")
    }

    /// The text of each zsh startup file: `.zshenv` and `.zshrc` both set the variables (the last word after
    /// `/etc/zprofile`'s `path_helper`); `.zprofile` is empty.
    public func zshFileText(_ name: String) -> String {
        guard name != ".zprofile" else {
            return "# Kite live-check fixture (AR.relaunch): nothing here.\n"
        }
        return """
        # Kite live-check fixture (AR.relaunch): only the stubs and the system folders on PATH.
        export PATH='\(path)'
        export CLAUDE_CONFIG_DIR='\(claudeConfig.path)'
        hash -r

        """
    }

    /// Claude Code's pid file for a stub `pid` started at `startedAt` in `cwd` (epoch milliseconds, as Claude writes).
    /// RCRESUME2: with `remoteControlName`, the file also says what Claude Code writes when Remote Control is turned
    /// on inside the session: a `bridgeSessionId` and the session's `name`.
    public static func pidRecord(
        sessionID: String, cwd: String, startedAt: Date, remoteControlName: String? = nil
    ) throws -> Data {
        var record: [String: Any] = [
            "sessionId": sessionID, "cwd": cwd,
            "startedAt": Int64((startedAt.timeIntervalSince1970 * 1000).rounded()), "status": "idle",
        ]
        if let remoteControlName {
            record[bridgeSessionKey] = stubBridgeSessionID
            record[sessionNameKey] = remoteControlName
        }
        return try JSONSerialization.data(withJSONObject: record, options: [.sortedKeys])
    }

    static let bridgeSessionKey = "bridgeSessionId"
    static let sessionNameKey = "name"
    /// An invented bridge id (the stub has no Remote Control; Kite only checks that one is there).
    static let stubBridgeSessionID = "session_arstub000000000000000000"

    /// The session id a process's arguments resume with the claude stub (`<interp> <bin>/claude --resume <id>`), or
    /// `nil` for any other process.
    public func resumedSessionID(arguments: String) -> String? {
        let words = arguments.split(separator: " ").map(String.init)
        guard words.contains(layout.script(.claude).path), let option = words.firstIndex(of: Self.resumeOption),
              words.indices.contains(option + 1)
        else { return nil }
        return words[option + 1].trimmingCharacters(in: CharacterSet(charactersIn: "'\""))
    }

    /// Whether a resumed stub's `arguments` carry Remote Control named `name` and the folder `folder` (RCRESUME:
    /// `--remote-control <name>`, `--add-dir <folder>`, as Kite's Resume types them again).
    public static func carriesLaunchOptions(
        _ arguments: String, remoteControlName name: String, folder: String
    ) -> Bool {
        arguments.contains("\(remoteControlOption) \(name)") && arguments.contains("\(addDirectoryOption) \(folder)")
    }

    /// Whether a resumed stub's `arguments` carry `--remote-control <name>` (RCRESUME2: the name from its pid file).
    public static func carriesRemoteControl(_ arguments: String, named name: String) -> Bool {
        arguments.contains("\(remoteControlOption) \(name)")
    }

    /// Whether `arguments` carry Remote Control at all.
    public static func carriesRemoteControl(_ arguments: String) -> Bool {
        arguments.split(separator: " ").contains { $0 == remoteControlOption }
    }

    public static let remoteControlOption = "--remote-control"
    public static let addDirectoryOption = "--add-dir"

    /// The build number after `build` (the copy's `CFBundleVersion`, bumped so the relaunch is "another build" as an
    /// installed update is); `nil` when it is not a number.
    public static func nextBuild(after build: String) -> String? {
        Int(build).map { String($0 + 1) }
    }
}

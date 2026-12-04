import Foundation

/// The copy's shells can only ever start the agent stubs (AUDIT3 run 7: New AI Session in New Worktree… → Create
/// started the real Claude Code CLI in the copy). Pure.
///
/// Root cause of run 7: the copy was launched with the person's own environment, so Kite captured the person's login
/// shell (`$SHELL -l -i`, their `.zshrc`) and every tab, the new worktree's AI tab included, typed a bare `claude` that
/// resolved to the real tool. The stubs were only on PATH in tabs where a check had typed `AgentStubCommand.exportPath`
/// first; every other way to start an agent (New AI Session, the sparkle, Resume, the worktree sheet, the coordinator)
/// bypassed them. Now every launch of the copy runs the fixture shell (`UpdateRelaunchFixture`: only the stubs and the
/// system folders on PATH, none of the person's startup files), and before every launch the harness asks that shell
/// what `claude` and `codex` resolve to and refuses to launch unless both are the stubs.
public enum CopyShellGuard {
    /// The variables only the fixture shell may set in the copy's launch environment.
    public static let ownedKeys: Set<String> = ["SHELL", "ZDOTDIR", "KITE_USER_ZDOTDIR"]

    /// The shell invocations the probe runs through the fixture shell's wrapper (which adds `-l`): an interactive
    /// login shell (a terminal tab, Kite's environment capture) and a non-interactive login shell (`-c` commands).
    public static let probeInvocations: [[String]] = [
        ["-i", "-c", AgentStubCommand.whichLine],
        ["-c", AgentStubCommand.whichLine],
    ]

    /// The copy's launch environment: `extra` (a check's own variables) with the fixture shell's `SHELL`. A check may
    /// not set an owned variable to anything else; `nil` then (the launch must be refused).
    public static func launchEnvironment(extra: [String: String], fixture: UpdateRelaunchFixture) -> [String: String]? {
        var environment = extra
        for (key, value) in fixture.launchEnvironment {
            if let other = extra[key], other != value {
                return nil
            }
            environment[key] = value
        }
        guard extra.keys.allSatisfy({ !ownedKeys.contains($0) || fixture.launchEnvironment[$0] == extra[$0] }) else {
            return nil
        }
        return environment
    }

    /// What is wrong with one probe's output: both `claude` and `codex` must resolve to exactly the stubs' scripts.
    /// An alias, a function, a path elsewhere, an empty answer or a missing record is a problem. Empty: safe.
    public static func problems(output: String, layout: AgentStubLayout) -> [String] {
        let paths = AgentStubCommand.resolvedPaths(in: output)
        let kinds = AgentStubKind.allCases
        guard paths.count == kinds.count else {
            return ["the probe printed \(paths.count) of \(kinds.count) answers: \(output.prefix(200))"]
        }
        var problems: [String] = []
        for (kind, path) in zip(kinds, paths) where path != layout.script(kind).path {
            let shown = path.isEmpty ? "nothing" : path
            problems.append("\(kind.program) resolves to \(shown), not the stub in \(layout.bin.path)")
        }
        return problems
    }
}

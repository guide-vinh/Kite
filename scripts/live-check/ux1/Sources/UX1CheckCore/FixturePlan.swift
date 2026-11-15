import Foundation

/// The fixture projects and shell files (neutral invented names; everything under the run's /private/tmp folder).
public enum FixturePlan {
    /// L1–L6, L9, L12: two small projects in one window.
    public static let projectA = "alpha-notes"
    public static let projectB = "beta-tools"
    /// L7: the large repository.
    public static let large = "gamma-large"
    /// L10: the held branch switch; L11: the commit checks.
    public static let switching = "delta-switch"
    public static let committing = "epsilon-commit"
    /// S2 (two windows) and S3 (no AI tool).
    public static let windowOne = "zeta-left"
    public static let windowTwo = "eta-right"

    public static let slowBranch = "held-branch"
    public static let refusedBranch = "other-branch"
    /// The file the refused switch would overwrite.
    public static let refusedFile = "shared.txt"
    /// Files changed (unstaged) in the small projects, for the Changes rows of L3, L5.
    public static let changedFiles = ["change-one.txt", "change-two.txt", "change-three.txt", "change-four.txt"]
    /// The file opened in the editor (L2, L4d, L9).
    public static let editorFile = "README.md"
    /// The tree folder with many files so the tree can scroll (L1).
    public static let treeFolder = "pages"

    public static func treeFileName(_ index: Int) -> String {
        String(format: "page-%03d.md", index)
    }

    /// What the alias prints when New AI Session types `claude` (L8).
    public static let aliasMarker = "fixture-ai-tool-ran"

    /// The login-shell rc of S1 and S2: `claude` exists only as an alias (UX1-10's slow path), no user rc is read.
    public static func zshrc(withAlias: Bool) -> String {
        var lines = ["# UX1 live-check fixture shell (generated; deleted after the run)",
                     "PS1='fixture %% '", "unsetopt BEEP"]
        if withAlias {
            lines.append("alias claude='printf \"%s\\n\" \(aliasMarker)'")
        }
        return lines.joined(separator: "\n") + "\n"
    }

    /// The L10 hook: holds `git switch` so keys pressed meanwhile can be watched.
    public static let postCheckoutHook = "#!/bin/sh\n/bin/sleep \(Timing.heldSwitchSeconds)\nexit 0\n"
    /// The L11 hook: rejects every commit message.
    public static let failingCommitMsgHook = "#!/bin/sh\necho 'fixture hook rejects this message' >&2\nexit 1\n"

    /// The L5 title loop typed into the terminal (a harmless shell loop; ⌃C stops it).
    public static let titleLoop = "while :; do printf '\\033]0;step %s\\007' \"$RANDOM\"; sleep "
        + Timing.titleRewriteSeconds + "; done"

    /// The environment of every git call that builds a fixture: no user or system config is read.
    public static func gitEnvironment(home: String) -> [String: String] {
        ["GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_NOSYSTEM": "1", "PATH": "/usr/bin:/bin", "HOME": home,
         "GIT_AUTHOR_NAME": "Sample Author", "GIT_AUTHOR_EMAIL": "sample@example.invalid",
         "GIT_COMMITTER_NAME": "Sample Author", "GIT_COMMITTER_EMAIL": "sample@example.invalid", "LC_ALL": "C"]
    }
}

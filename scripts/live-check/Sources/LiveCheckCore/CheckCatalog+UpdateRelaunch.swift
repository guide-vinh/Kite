import Foundation

extension CheckCatalog {
    /// AUTORESUME (ADR 2026-12-03 resume-agent-sessions-after-an-update) and UPDATEWAIT (ADR 2026-12-04
    /// update-waits-for-running-commands): the update relaunch as Sparkle runs it, through the copy's Debug-only
    /// `updateRelaunch` hook command (nothing downloaded or installed). Background mode only. Fixture: `in-sync`; the
    /// copy runs with a fixture `ZDOTDIR` whose PATH holds only the stubs and the system folders.
    static let updateRelaunchChecks: [CheckDefinition] = [
        CheckDefinition(id: "AR.relaunch", title: "An update relaunch resumes the agent sessions by id", expected: """
        in-sync, two terminal tabs, each running the claude stub with its own Claude pid file (session ids A and B); \
        command -v claude in a tab is the stub. The tabs' record names both sessions. The update relaunch: the \
        relaunch marker (written by the running copy) names both tabs; Terminate is answered; the copy's build is \
        bumped (as an installed update) and the copy launched again: both tabs come back and, without input, each \
        runs the claude stub with --resume and its own id (A in the first tab, B in the second); the marker is gone.
        """),
        CheckDefinition(id: "UW.wait", title: "An update relaunch waits for a running command", expected: """
        in-sync, an idle claude stub in one tab and a long sleep in a second tab. The update relaunch is held: the \
        window asks "1 terminal is still running a command" with Update When They Finish, Update Now and Later. Later: the copy keeps running \
        and so does sleep. Again, then Update When They Finish: the copy still runs while sleep runs; after ⌃C ends \
        sleep, the copy quits on its own (the relaunch went on). The idle stub is not counted.
        """),
    ]
}

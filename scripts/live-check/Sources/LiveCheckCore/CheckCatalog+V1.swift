import Foundation

extension CheckCatalog {
    /// The V1 checks (Lead, LC1), run before A–Z. Fixtures: `projects/p1`…`projects/p8` and the rest of the harness's.
    static let v1Checks: [CheckDefinition] = [
        CheckDefinition(id: "V1.soak", title: "30-minute terminal soak", expected: """
        Continuous output in a Kite-engine terminal tab for 30 minutes: the copy stays alive, no crash report \
        appears, the terminal still responds afterwards; memory and CPU sampled and a screenshot taken every \
        5 minutes (sampling and screenshots need no focus).
        """, timeout: Timing.soakTimeout),
        CheckDefinition(id: "V1.replay", title: "Claude Code recordings render", expected: """
        make replay-claude on the scrubbed recordings: every recording replays and its report is written.
        """, prerequisite: CheckPrerequisite(
            relativePath: "recordings/claude/scrubbed",
            missingReason: "no Claude recordings on this Mac: recordings/claude/scrubbed is absent; the user "
                + "records them with make run-termrec"
        ), timeout: Timing.replayTimeout),
        CheckDefinition(id: "V1.claude", title: "claude (the harness's stub) start and quit", expected: """
        Start `claude` once in the copy's terminal at a fixture root: the harness's claude stub (stubs/bin, put on \
        the tab's PATH and started by its path; never the real tool), whose interface shows; quit with Escape on a \
        folder-trust question, else Ctrl-C twice (never /exit: typing it would be a prompt line). No prompt is sent; \
        no claude process is left and the shell answers afterwards.
        """, timeout: Timing.claudeCheckTimeout),
        CheckDefinition(id: "V1.switch8", title: "8 projects, switch under 100 ms", expected: """
        Projects p1…p8 open in one window. Switching by rail click, by the project switcher and by the switcher \
        shortcut is each measured and under 100 ms; terminals keep running and printing; background projects get \
        the bell mark; no screenshot shows an empty frame.
        """, manualParts: [
            "flicker between frames: a screenshot after each switch cannot show it and drawing is not observable by AX",
        ], timeout: Timing.switchCheckTimeout),
        CheckDefinition(id: "V1.restore", title: "Relaunch restores projects and tabs", expected: """
        Quit the copy with several projects and tabs open and launch it again: the same projects, the selected \
        project and their tabs come back.
        """),
        CheckDefinition(id: "V1.perf", title: "Launch under 1 s, memory with 8 projects and 20 tabs", expected: """
        Cold launch to a usable window under 1 s; memory measured with 8 projects and 20 terminal tabs open.
        """, timeout: Timing.perfCheckTimeout),
        CheckDefinition(id: "V1.updater", title: "Updater present, automatic checks off, no network", expected: """
        The copy has its updater: Info.plist has the update feed and the public key, and the app menu's Check for \
        Updates… exists (read by AX, never pressed). The harness turned automatic checks off in the copy only: \
        SUEnableAutomaticChecks and SUAutomaticallyUpdate read back NO in its Info.plist and preferences, and Kite's \
        "Check for updates automatically" setting reads back off. The copy's process tree holds no internet socket \
        10 s after its launch, after the menu read and at the end.
        """, timeout: Timing.updaterCheckTimeout),
    ]
}

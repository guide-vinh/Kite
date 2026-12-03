import Foundation

extension CheckCatalog {
    /// TERMTAB (0.1.8, ADR 2026-12-03 terminal-tabs-in-the-editor-area): a terminal moves between the terminal panel
    /// and the editor area's tab strip with ⌃⌘T and keeps its session; the placement survives a relaunch. Fixture:
    /// `in-sync` (Kite engine, its view is AX text).
    static let termTabChecks: [CheckDefinition] = [
        CheckDefinition(id: "TT.move", title: "A running terminal moves to the editor area and back", expected: """
        in-sync, one terminal tab: the shell prints its PID, then a loop prints 600 numbered lines over about 15 s. \
        While it prints, ⌃⌘T moves the tab into the editor area's strip (an editor tab with the action "Move to \
        Terminal Panel", no pill left in the panel) and the output keeps arriving there; ⌃⌘T again moves it back to \
        the panel (one pill, no editor terminal tab). The loop ends with its last line, the shell prints the same PID \
        again (the process was never restarted, and it is still a descendant of the copy), and ⌘Home shows line 1 \
        of the loop with the earlier prompt above it (the scrollback is intact); ⌘End returns to live.
        """, manualParts: [
            "\"no flicker longer than a frame\" while the view changes container: judged by a person watching, the "
                + "check only proves the session, process and scrollback stay",
        ]),
        CheckDefinition(id: "TT.restore", title: "Relaunch restores each terminal to its place", expected: """
        in-sync, two terminal tabs; the first moved to the editor area with ⌃⌘T (one editor terminal tab, one panel \
        pill). Quit (Terminate answered if asked) and relaunch: again one terminal tab in the editor area's strip and \
        one pill in the panel, and the editor area shows that terminal (not its empty state "No file open").
        """),
    ]
}

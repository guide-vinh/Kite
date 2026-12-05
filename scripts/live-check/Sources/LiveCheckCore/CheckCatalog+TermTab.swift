import Foundation

extension CheckCatalog {
    /// TERMTAB (0.1.8, ADR 2026-12-03 terminal-tabs-in-the-editor-area): the terminals move between the terminal panel
    /// and the editor area's tab strip (⌃⌘T, the strips' buttons; ADR 2026-12-04 terminal-layout-mode) and keep their
    /// sessions; the placement survives a relaunch. Fixture:
    /// `in-sync` (Kite engine, its view is AX text).
    static let termTabChecks: [CheckDefinition] = [
        CheckDefinition(id: "TT.move", title: "A running terminal moves to the editor area and back", expected: """
        in-sync, one terminal tab: the shell prints its PID, then a loop prints 600 numbered lines over about 15 s. \
        While it prints, ⌃⌘T shows the terminals as tabs (an editor tab with the action "Show Terminals in Panel", \
        no pill left in the panel) and the output keeps arriving there; the editor strip's Maximize button hides the \
        sidebar (the editor area alone) and pressed again brings it back; the strip's "Show Terminals in Panel" \
        button moves the tab back to the panel (one pill, no editor terminal tab). The loop ends with its last line, \
        the shell prints the same PID again (the process was never restarted, and it is still a descendant of the \
        copy), and ⌘Home shows line 1 of the loop with the earlier prompt above it (the scrollback is intact); ⌘End \
        returns to live.
        """, manualParts: [
            "\"no flicker longer than a frame\" while the view changes container: judged by a person watching, the "
                + "check only proves the session, process and scrollback stay",
        ]),
        CheckDefinition(id: "TT.restore", title: "Relaunch restores each terminal to its place", expected: """
        in-sync, two terminal tabs; the panel header's "Show Terminals as Tabs" button (as ⌃⌘T) moves both to the \
        editor strip (two editor terminal tabs, no panel pill). Quit (Terminate answered if asked) and relaunch: both \
        terminal tabs in the editor area's strip and no pill in the panel, and the editor area shows a terminal (not \
        its empty state "No file open"). Afterwards the project is back in Split mode.
        """),
        CheckDefinition(id: "TT.modes", title: "Layout switch with several terminals and around maximize", expected: """
        in-sync, three panel tabs each printing its own marker, the middle one selected. ⌃⌘T moves all three into the \
        editor strip with the middle one shown and no "No terminal" panel left; the strip's New Tab opens a fourth \
        there; with the editor area maximized by the strip's Maximize, ⌃⌘T shows all four in the panel; with the panel \
        maximized, ⌃⌘T moves all four up and the editor area shows a terminal; at a narrow window width the strip keeps \
        New Tab, Show Terminals in Panel and Maximize, shows its » menu and keeps the active chip in view; every \
        editor terminal closed by its Close Tab action, the editor area shows "No terminal" with New Terminal (not \
        "No file open"); ⌃⌘T shows the panel's empty state and ⌃⌘T again goes back to the editor area's. Two tabs, \
        then a Vietnamese relaunch restores them as tabs.
        """, manualParts: ["the Vietnamese strip: labels fit, no clipped or English text (screenshot)"]),
        CheckDefinition(id: "TT.fullscreen", title: "Tab strips in full screen", expected: """
        in-sync in full screen (⌃⌘F): the panel header's pill and Maximize Terminal button lie inside the window, an \
        Accessibility hit test at their centre lands on them and no other window of the copy is over them (no title \
        band covers the top row); the same with the terminal maximized, and in Tabs mode (⌃⌘T) for the editor \
        strip's terminal tab. A screenshot of each; then ⌃⌘T back to Split mode and ⌃⌘F to leave full screen.
        """),
        CheckDefinition(id: "TT.imagelink", title: "A clicked image path shows in Split and Tabs mode", expected: """
        editor-sample, one terminal: it fills its screen with the absolute path of stripes.png. Split mode: a ⌘-click \
        on a path opens the panel's Image Viewer. ⌃⌘T (Tabs mode): after a second image's path, the terminal fills \
        its screen with stripes.png's again; a ⌘-click opens the Image Viewer as the active editor tab ("640 × 400 \
        pixels", "2 of 2") and the terminal tab stays; Previous Image shows the other image ("1 of 2", the chip \
        follows); Close Image Viewer closes the tab and the terminal shows. A ⌘-click on Sample.swift:1 opens \
        Sample.swift as the active tab with its text. ⌘T, then Open Last Image (⌥⌘I) in the new terminal: the viewer \
        tab says "No image path in this tab’s output yet." The strip's "Show Terminals in Panel" ends in Split mode. \
        Background mode: the click goes through the copy's hook to the view under the point; idle window and hosted \
        runner: a real ⌘-click with the pointer.
        """),
    ]
}

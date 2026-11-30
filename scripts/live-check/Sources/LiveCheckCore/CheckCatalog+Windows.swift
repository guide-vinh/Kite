import Foundation

extension CheckCatalog {
    /// L–R of `kiem-tra.sh`: projects in one window, rail bell, maximized terminal, per-pane zoom, tab overflow,
    /// new window and restore.
    static let windowChecks: [CheckDefinition] = [
        CheckDefinition(id: "L", title: "Open a project into the current window", expected: """
        Settings > General > Projects: "Open projects in" is "Current window". ⌘O opens in-sync, then ahead: still \
        one window, the rail has both, ahead is selected. In ahead run sleep 1000 and open README.md; click the \
        in-sync tile on the rail, then ahead again: sleep still runs, the README.md tab is still there. Then ⌃C \
        stops sleep.
        """),
        CheckDefinition(id: "M", title: "Bell on the rail", expected: """
        In in-sync type: sleep 2; printf '\\a' and switch to ahead at once: the in-sync tile on the rail gets a dot \
        in its top-left corner. Click in-sync: the dot and the tab's mark are both gone.
        """, manualParts: ["the bell badge's place (top-left of the tile): drawn, not an AX property (screenshot)"]),
        CheckDefinition(id: "N", title: "Maximize the terminal", expected: """
        In in-sync press the Maximize button next to the sparkle button (or ⇧⌘' JetBrains / ⇧⌘↩ classic): only the \
        terminal is left, beside the rail drawn collapsed. Press again: the layout returns exactly as before. Then \
        ⌃⌘F (full screen) → maximize → \
        restore → ⌃⌘F to leave; and maximize first, then ⌃⌘F: both ways only the terminal shows in full screen.
        """),
        CheckDefinition(id: "O", title: "Bell while maximized", expected: """
        In ahead type: sleep 5; printf '\\a' and switch to in-sync at once and maximize the terminal: ahead's tile \
        on the collapsed rail gets the needs-you mark (a window without a rail: a bell button after the Restore \
        button); pressing it shows ahead.
        """),
        CheckDefinition(id: "P", title: "Zoom per pane", expected: """
        In in-sync open README.md. Click in the terminal, ⌘+ twice: only the terminal text grows. Click in the \
        editor, ⌘+: only the editor text grows. Then ⌘- back to the old size in both.
        """),
        CheckDefinition(id: "Q", title: "Terminal tab strip overflow", expected: """
        Press "+" until there are 7 terminal tabs, narrow the window to its minimum: only whole pills, a "»N" button \
        before "+". Choosing a tab in the "»N" menu scrolls that tab into view. Swipe the strip with the trackpad and \
        with the scroll wheel: it comes to rest on pill edges, no pill is cut. Then close the extra tabs and widen \
        the window again.
        """, manualParts: [
            "trackpad swipe of the strip: a gesture with phases and momentum cannot be posted to a PID",
        ]),
        CheckDefinition(id: "R", title: "New window, reopening the app", expected: """
        Settings > General > "Open projects in": choose "New window". ⌘O opens third: a new window. ⌘O opens \
        in-sync again: the first window comes forward with in-sync selected. Switch back to "Current window". ⌘Q, \
        then launch the copy again: the windows come back with their projects and selected project, no extra \
        window, no Welcome left open. ⌘Q again; open fixtures/open-later/one with the copy (by its path, as \
        open -a does): the copy launches, restores, and open-later/one joins the first window. Drop \
        fixtures/open-later/two from Finder on the copy's Dock icon: it joins the current window.
        """, manualParts: ["Dock drop: a real drag onto the Dock icon moves the real mouse, so a person does it"]),
    ]
}

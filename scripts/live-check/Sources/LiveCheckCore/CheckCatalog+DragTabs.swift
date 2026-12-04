import Foundation

extension CheckCatalog {
    /// DRAGTABS (ADR 2026-12-03 terminal-tabs-drag-between-strips): a terminal tab dragged from the panel to the editor
    /// strip and back keeps its session. The drag moves the real pointer (an AppKit drag session follows it), so it
    /// runs only while the Mac has been idle 20 s (`PointerDragPolicy`), else NOT RUN with the reason.
    static let dragTabsChecks: [CheckDefinition] = [
        CheckDefinition(id: "DT.move", title: "A terminal tab drags to the editor strip and back", expected: """
        in-sync, one terminal tab: the shell prints its PID. With the Mac idle at least 20 s (else NOT RUN), the real \
        pointer drags the pill from the panel's strip onto the editor area's strip: the tab is now a terminal tab \
        there (an editor tab with the action "Show Terminals in Panel", no pill left in the panel). The pointer then \
        drags that editor tab onto the panel's header: one pill again, no editor terminal tab. The shell prints the \
        same PID (never restarted, still a descendant of the copy). The cursor is put back where it was; the drag \
        stops if the cursor moves on its own (someone took the mouse).
        """, manualParts: [
            "the insertion line while hovering and the drop animation: judged by a person watching (renders "
                + "dragtabs-* show the line)",
        ]),
        CheckDefinition(id: "DT.pointer", title: "Tabs, divider and window under the real pointer", expected: """
        editor-sample with Sample.swift, README.md and stripes.png open and two terminals. \
        Each drag moves the real pointer and runs only while the Mac has been idle at least 2 s (else NOT RUN; \
        docs/slp/handoff/work/dtmove/run.sh runs it in an idle window the PO grants). (a) Sample.swift's tab dropped \
        after stripes.png: the file tabs read README.md, stripes.png, Sample.swift. (c) The first pill, selected, \
        dropped after the second: the selected pill is the second. (b) A pill dropped on the editor strip's first slot \
        is a terminal tab there; dropped on the panel header's "+" it is a pill again. (d) The column divider, \
        mid-window, dragged 20 pt left: the sidebar is 20 pt narrower; dragged 20 pt right: it is back (both \
        directions stay inside the allowed widths on a 1024 pt screen as on a large one). In (a) to (d) the window frame is unchanged. (e) Empty strip space right of the \
        last tab, dragged 40 pt right and 20 pt down (a window that reaches the Dock is first made shorter): the window \
        moved by that; a second drag moves it back. The \
        window frame, tab order, selected pill and sidebar frame are logged and the window captured after each drag.
        """, manualParts: [
            "the insertion line while hovering: judged by a person from the screenshots",
        ]),
    ]
}

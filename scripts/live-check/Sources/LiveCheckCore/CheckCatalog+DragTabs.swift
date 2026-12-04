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
    ]
}

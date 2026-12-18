import Foundation

extension CheckCatalog {
    /// SPLIT (ADR 2026-12-04 editor-split-panes): the editor area split into two side-by-side panes. Each pane has its
    /// own tab band, read by Accessibility as a group "Editor tabs"; split is two such groups.
    static let splitChecks: [CheckDefinition] = [
        CheckDefinition(id: "SP.keys", title: "⌘\\ splits and joins, ⌃⌘← / ⌃⌘→ focus a pane", expected: """
        editor-sample with Sample.swift and README.md open (README.md active), one "Editor tabs" group. ⌘\\ (in the \
        background the copy's command channel, route splitEditorTab): two "Editor tabs" groups, Sample.swift's chip in \
        the left one and README.md's in the right one. ⌃⌘← (focusLeftEditorPane): the window title names Sample.swift; \
        ⌃⌘→ (focusRightEditorPane): it names README.md. ⌘\\ again: one group with both chips. The window is captured \
        after each step.
        """),
        CheckDefinition(
            id: "SP.edge",
            title: "A tab dragged to the editor's right edge opens the right pane",
            expected: """
            editor-sample with Sample.swift and README.md open (README.md active), unsplit. With the Mac idle (else NOT \
            RUN "needs idle"), the real pointer drags README.md's chip to 90 % of the editor area's width, mid-height \
            below the tab band, hovers 0.5 s (the window captured while hovering) and lets go: two "Editor tabs" groups, \
            README.md's chip in the right one. Then that chip is dragged onto the left band's Sample.swift chip (the slot \
            after it): one group again with both chips. The cursor is put back; a drag stops if the cursor moves on its \
            own.
            """,
            manualParts: [
                "the edge drop highlight while hovering: judged by a person from the hover screenshot",
            ]
        ),
        CheckDefinition(id: "SP.relaunch", title: "The split survives a quit and relaunch", expected: """
        editor-sample with Sample.swift and README.md open, split by ⌘\\ (README.md in the right group). The copy \
        quits the harness's usual way (Terminate answered if asked) and is launched again: the project window shows \
        two "Editor tabs" groups again, Sample.swift in the left one and README.md in the right one. The clean-up \
        joins the panes again (⌃⌘→, then ⌘\\).
        """),
    ]
}

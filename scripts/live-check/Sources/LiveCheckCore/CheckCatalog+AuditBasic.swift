import Foundation

extension CheckCatalog {
    /// AUDITBASIC (QA audit of the basic everyday features, 2026-12-04): background-mode checks, matrix in
    /// docs/slp/handoff/work/auditbasic/MATRIX.md.
    static let auditBasicChecks: [CheckDefinition] = [
        CheckDefinition(
            id: "AB.editor",
            title: "Editor basics: caret, keyboard selection, typing, undo, disk",
            expected: """
            editor-sample/Sample.swift: the caret placed by AX on line 2 then line 6; ⇧↓ ⇧→ select, → collapses; Return \
            after an 8-space line indents by 8; abc typed lands there and the tab shows unsaved; Edit > Undo (AXPress) \
            changes the text; a change on disk while dirty keeps the typed text.
            """,
            manualParts: ["the current line, selection, gutter and dirty mark in the PNGs: judged by a person"]
        ),
        CheckDefinition(id: "AB.disk", title: "Files changed outside Kite, tree refresh, big file", expected: """
        ab-tree: a clean tab reloads a change on disk; created, renamed, deleted files (accents, spaces) show in the \
        tree within 6 s, also in an expanded folder; collapse hides; a 2.5 MB file opens read-only and refuses typing.
        """, timeout: .seconds(240)),
        CheckDefinition(
            id: "AB.git",
            title: "Changes panel: stage, discard asks, commit, edge repositories",
            expected: """
            ab-git lists modified, deleted, untracked, spaced and accented names; Stage stages; Discard… asks first; a \
            typed message and Commit commit. A repository with no commits, a detached HEAD, a merge conflict and a plain \
            folder each open with readable texts.
            """,
            timeout: .seconds(300)
        ),
        CheckDefinition(
            id: "AB.term",
            title: "Terminal basics: Unicode, colours, scrollback, clear, ⌘T, resize",
            expected: """
            p1: typed Unicode echoes back, colours and wide characters print, 3000 lines show the last, clear empties the \
            view, ⌘T adds a tab whose shell answers, a narrower window gives fewer columns.
            """,
            timeout: .seconds(240)
        ),
        CheckDefinition(id: "AB.close", title: "Return key in commit field and editor; close a dirty tab", expected: """
        ab-ret: Return (key code 36) adds a line break in the commit field and in the editor. Closing the window with a \
        dirty tab and answering Don't Save closes it and the copy keeps answering Accessibility every second for 12 s.
        """),
    ]
}

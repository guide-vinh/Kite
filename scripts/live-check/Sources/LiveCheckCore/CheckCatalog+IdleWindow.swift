import Foundation

/// IDLEWIN (scripts/live-check/idle-window.sh): every check that needs a real pointer, real keys or a frontmost copy,
/// run in classic mode inside one idle window the PO grants. `IW.*` are the checks the AUDITBASIC matrix had no check
/// for (cells marked IDLE / NOROUTE in docs/slp/handoff/work/auditbasic/MATRIX.md); in `--mode background` each stops
/// at its first real input as NOT RUN "needs idle".
public extension CheckCatalog {
    /// `--checks idle` selects the idle window's second part; the first part, `DT.pointer`, `IW.chatdrop`, `SP.edge`
    /// and `TT.imagelink` (real ⌘-clicks on terminal links), runs on its own (they move the real cursor, so the touch
    /// watch runs without its cursor guard there).
    static let idleWindowGroup = "idle"

    /// Most important first (a stop early on still yields them): drag, then terminal keys, then the rest. The run
    /// itself goes in catalog order, which keeps this order (terminal rows, then LF/IW rows).
    static let idleWindowPointerRows = ["DT.pointer", "IW.chatdrop", "SP.edge", "TT.imagelink"]
    /// TT.fullscreen and TT.fsrestore (full screen takes a Space of its own, the copy frontmost) and SP.keys (classic
    /// split keys) join the rest; all stay in catalog order.
    static let idleWindowRows = [
        "C", "D", "I", "L", "M", "N", "L2.term.keys", "TT.fullscreen", "TT.fsrestore", "IW.cycle", "IW.edit", "IW.ctx",
        "IW.term", "IW.hunk", "SP.keys",
    ]

    /// Rough seconds per check in classic mode, launch and clean-up included (TEMIG05 and DTMOVE run logs).
    static let idleWindowEstimates: [String: Int] = [
        "DT.pointer": 45, "C": 10, "D": 8, "I": 20, "L": 15, "M": 12, "N": 25, "L2.term.keys": 15,
        "IW.cycle": 15, "IW.edit": 30, "IW.ctx": 20, "IW.term": 12, "IW.chatdrop": 30, "IW.hunk": 20,
        "SP.edge": 30, "TT.fullscreen": 30, "SP.keys": 20, "TT.fsrestore": 60, "TT.imagelink": 50,
    ]

    internal static let idleWindowChecks: [CheckDefinition] = [
        CheckDefinition(id: "IW.cycle", title: "Real ⌘` / ⇧⌘` step through the projects", expected: """
        LF.cycle with real key events (classic mode, the copy frontmost) instead of the command channel: p1, p2, p3 \
        in one window; ⌘` three times shows the next project in rail order, wrapping p3 → p1; ⇧⌘` three times the \
        previous one, wrapping p1 → p3. Background mode: NOT RUN "needs idle" at the first key.
        """),
        CheckDefinition(id: "IW.edit", title: "Editor click and ⌘ menu keys; ⇧⇧ and Go to File", expected: """
        editor-sample/Sample.swift. A click with the real pointer on the empty line 4 puts the caret there. Typed \
        text then Undo's key (a real key event, read from the menu item) gives the text back. Line 1 selected, Copy's \
        key, the caret at the end, Paste's key: line 1 is pasted there; Undo removes it. Find's key moves the \
        keyboard to a find field; Esc. Go to Line's key opens its field; 6 and Return put the caret on line 6. A \
        typed line and Save's key write the file to disk. ⇧⇧ (two shift taps) opens Search Everywhere; Esc closes \
        it. Open Quickly's key (Go to File) opens Search Everywhere on Files; README.md and Return open it. The \
        copy's Copy and Paste use its own named pasteboard: the person's clipboard is untouched.
        """, manualParts: ["the caret and the panels in the PNGs: judged by a person"]),
        CheckDefinition(id: "IW.ctx", title: "File tree context menu", expected: """
        iw-tree (a.txt): the row's context menu (a real right click) lists New File…, Rename…, Move to Trash and \
        Copy Path. New File… with b.txt makes b.txt; Rename… on b.txt to c.txt renames it on disk; Move to Trash on \
        c.txt asks first and Cancel keeps it.
        """),
        CheckDefinition(id: "IW.term", title: "Terminal copy and paste with real ⌘ keys", expected: """
        p1's terminal: echo IWCOPY-$((20+3)); Select Output of Last Command (else Select All's key) and Copy's key; \
        echo P- typed, Paste's key and Return: the line reads echo P-IWCOPY-23 (the copied output came back through \
        the clipboard). Copy and Paste use the copy's own named pasteboard: the person's clipboard is untouched.
        """),
        CheckDefinition(id: "IW.chatdrop", title: "Drop an image file onto the Chat composer", expected: """
        LF.chatsend's setup (the claude stub in p1, its Chat open) and an invented PNG, iw-drop.png, in p1's tree. A \
        real-pointer drag of its tree row onto the composer shows a thumbnail named iw-drop.png with a Remove image \
        button; Describe this image typed and sent with ↩ empties the thumbnails, and the stub reads one bracketed \
        paste: the message, a blank line, then the file's own path. Background mode: NOT RUN "needs idle" at the drag.
        """, manualParts: ["the thumbnail in the PNG: judged by a person"]),
        CheckDefinition(id: "IW.hunk", title: "Hunk chips with the real pointer (HUNKS K6)", expected: """
        iw-hunks/f.txt with lines 2 and 18 edited (two hunks). A real click on its Changes row opens the diff with \
        Stage Hunk on both hunks; a real click on Discard Hunk… asks first and Cancel keeps the file. With the \
        keyboard in the diff (a real click on its lines), a real click on the second Stage Hunk stages line 18 only, \
        once, and the keyboard stays in the diff: a real ⌥S right after stages line 2.
        """),
    ]
}

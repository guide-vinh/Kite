import Foundation

extension CheckCatalog {
    /// A–K of `kiem-tra.sh`: launch, keymap, AI session, branch line, amend, Vietnamese input, bell, ⌘W, appearance.
    static let appAndTerminalChecks: [CheckDefinition] = [
        CheckDefinition(id: "A", title: "The copy opens", expected: """
        The copy (KiteAgentCheck.app) opens; macOS does not block it (if it does: Open from the context menu, or \
        System Settings > Privacy & Security > Open Anyway). Kite > About shows the version (build) of the given app.
        """),
        CheckDefinition(id: "B", title: "Keymap has a filter", expected: """
        Settings > Keymap, type "New AI Session": the frame ends right below the one row, with a bottom border. \
        Clear the filter: the whole page does not scroll, the table scrolls inside its frame.
        """, manualParts: [
            "the filtered box's bottom border: drawn, not an Accessibility element (see the screenshot)",
        ]),
        CheckDefinition(id: "C", title: "New AI Session", expected: """
        Open project fixtures/in-sync. Settings > General > AI agents: Default agent Custom (step 50 A2, f1), then \
        in Custom command enter the path of fixtures/bin/kite-stand-in (set as the field's value, never through the pasteboard). Press ⇧⌘T: a new tab prints "stand-in running" and \
        is back at the shell 5 seconds later. Press the sparkle button next to "+": the same. The File menu has \
        "New AI Session" right after "New Terminal Tab". Right after the press the sparkle dims a little and lights \
        up again (fast; not seeing it is fine).
        """),
        CheckDefinition(id: "D", title: "AI command that does not exist", expected: """
        Change the Custom command (Default agent Custom) to kite-no-such-tool, press ⇧⌘T: the tab opens a plain shell, types nothing, and a notice \
        names kite-no-such-tool; × dismisses it. Then clear the command field back to empty.
        """),
        CheckDefinition(id: "E", title: "Branch line", expected: """
        Project in-sync: the branch line has no "↑0 ↓0". Open project ahead: it shows "↑1" (and no "↓0").
        """, manualParts: [
            "the drawn line shows ↑1 for ahead and no ↑0 ↓0: glyphs are drawn, not observable by AX (screenshots)",
        ]),
        CheckDefinition(id: "F", title: "Amend in a narrow window", expected: """
        In ahead: drag the window to its narrowest, text size Extra Large, start Amend. The first line of the \
        message shows in full, not cut.
        """),
        CheckDefinition(id: "G", title: "Vietnamese input, SwiftTerm terminal", expected: """
        Settings > Shell > turn off "Kite terminal" (on by default), open a new tab. With OpenKey Telex type (no Enter): \
        tieesng → tiếng, Vieejt → Việt, nguwowif → người, dduwowngf → đường, eej then Backspace → empty. Clear the \
        line, type "git push" very fast 10 times: right every time, never "git puâh".
        """, manualParts: [CheckCatalog.telexPart]),
        CheckDefinition(id: "H", title: "Vietnamese input, Kite terminal", expected: """
        Turn on "Kite terminal", open a new tab, and repeat exactly what check G does.
        """, manualParts: [CheckCatalog.telexPart]),
        CheckDefinition(id: "I", title: "Terminal bell", expected: """
        Type: printf '\\a' → one soft flash, no sound. In a tab that is not selected: the "Needs you" mark; \
        selecting the tab removes the mark.
        """, manualParts: [
            "no sound: whether the bell is silent can only be heard by a person",
            "the soft flash: its overlay is hidden from Accessibility",
        ]),
        CheckDefinition(id: "J", title: "⌘W while typing a commit message", expected: """
        Open a file diff, click in the commit message field, type two letters, press ⌘W: the file tab closes, the \
        caret stays in the message field, and typing continues there.
        """),
        CheckDefinition(id: "K", title: "Light/dark and large text", expected: """
        Light and Dark appearance (one launch each, Kite's Appearance setting written into the copy; the system \
        setting is never changed), and text size Extra Large in Kite: no text is cut or overlaps on the screens \
        seen so far.
        """, manualParts: [
            "no text cut or overlapping in Light and Dark at Extra Large: drawing (AX keeps a cut label's full text); "
                + "see the screenshots and the texts noted as partly outside their window",
        ]),
    ]

    /// G and H: the part no posted event can produce.
    static let telexPart = "Vietnamese with OpenKey Telex and fast \"git push\" with Telex on: OpenKey is a global "
        + "event tap; events posted to the copy's PID bypass it, so a person types on the keyboard"
}

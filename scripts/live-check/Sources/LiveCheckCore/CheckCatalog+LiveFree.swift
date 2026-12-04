import Foundation

extension CheckCatalog {
    /// LIVEFREE (ADR 2026-12-03 live-checks-while-the-person-works): checks written for `--mode background`, where the
    /// copy is never frontmost. They use Accessibility actions on the copy's own elements and the copy's Debug-only
    /// command channel only, so they run while the person works; they also run in the other modes.
    static let liveFreeChecks: [CheckDefinition] = [
        CheckDefinition(id: "LF.terms", title: "Terms at launch: Accept closes the sheet", expected: """
        A launch without the terms accepted (the copy's terms.acceptedVersion deleted, no pre-acceptance argument) \
        shows the Terms & Conditions sheet with Accept (the default button) and Quit Kite. Accept (AXPress) closes the \
        sheet, the copy keeps running, and terms.acceptedVersion is then set in the copy's own domain.
        """),
        CheckDefinition(id: "LF.chat", title: "Chat toggle opens and closes the Chat pane", expected: """
        p1 with the claude stub running in its terminal: the tab's Chat control is enabled; pressing it (AXPress) \
        opens the Chat pane (its "Close Chat" button shows), pressing it again closes it (no "Close Chat").
        """),
        CheckDefinition(id: "LF.rail", title: "Rail with three projects, captured in the background", expected: """
        p1, p2 and p3 open in one project window: the rail lists the three project tiles in open order; the window \
        is captured by its id while another app is frontmost and the image is not blank.
        """, manualParts: [
            "the rail's look in the PNG (corners, badges, spacing): judged by a person or a render review",
        ]),
        CheckDefinition(id: "HUB.dash", title: "Coordinator dashboard: rows, Answer in Coordinator, hide", expected: """
        The fixture hub (projects.md and ledger.md listing alder, birch and cedar, each with docs/slp/STATUS.md) is \
        the copy's coordinator folder, its dashboard starts hidden and its one restored tab is tagged as the \
        coordinator's; in that tab the claude stub is put first on PATH and `command -v claude` must name the stub. \
        ⌃⌥⌘D (command channel) shows the dashboard: "Waiting for you" with alder's decision card and one Answer in \
        Coordinator, "Supervisors", every project named. Answer in Coordinator (AXPress), with Claude Code not running \
        there, starts the coordinator (its line runs the stub) and types the draft once it runs: the stub's echo \
        shows "About alder's decision" and the question, and no Return. The stub quits by its cue; ⌃⌥⌘D hides the \
        dashboard.
        """, manualParts: [
            "the panel's look in the PNGs (card, chips, spacing): judged by a person or a render review",
        ]),
        CheckDefinition(id: "LF.chatsend", title: "Chat composer sends into the session", expected: """
        The copy uses a fixture Claude Code folder (chat.claudeConfigFolderOverride) holding the claude stub's pid \
        record and a short transcript. p1 with the stub running (its paste cue: bracketed paste on, input echoed): \
        the Chat control opens the Chat, its composer ("Message to Claude") has the keyboard and the transcript's \
        prompt shows. Two lines typed with ⇧↩ between them and sent with ↩ reach the stub as one bracketed paste \
        holding both lines, then one Return. With the prompt written to the transcript the Chat shows it and \
        "Sending…" is gone. An invented PNG pasted through the command channel (the copy's own private pasteboard, \
        never the person's) shows as "Pasted image 1" with "Remove image"; "Describe this image" sent with ↩ reaches \
        the stub as one paste of the message, a blank line and the image's temp file path in the copy's own temp \
        folder, then one Return, and that file exists. With the record busy the Stop button shows; with it waiting \
        for a permission prompt the \
        "Claude is waiting for a choice in the terminal" notice and Show Terminal show. Stop (AXPress), with the \
        record busy again, sends Esc: the stub ends. Screenshots: composer empty, with text, working, waiting, \
        narrow window.
        """, manualParts: [
            "the composer's look in the PNGs, light and dark (one run per APPEARANCE): judged by a person",
        ]),
        CheckDefinition(id: "LF.cycle", title: "⌘` / ⇧⌘` step through the projects in rail order", expected: """
        p1, p2 and p3 open in one project window. ⌘` (command channel, key code 50) three times shows the next project \
        in rail order each time, wrapping from p3 to p1; ⇧⌘` three times shows the previous one, wrapping from p1 to \
        p3. The shown project is read by AX: the window title names it and its tile says "current project".
        """),
        CheckDefinition(id: "LF.curline", title: "Only the caret's line has the current-line band", expected: """
        editor-sample/Sample.swift: the caret is put on lines 1 to 5 in turn (AX selection, each drawn), then ↓ twice \
        (command channel). The window screenshot, sampled right of each short line's text, shows the band on line 7 \
        only; also after README.md and back. Light and dark (one run per APPEARANCE).
        """),
    ]
}

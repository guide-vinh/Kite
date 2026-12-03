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
    ]
}

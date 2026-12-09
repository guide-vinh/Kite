import Foundation

public extension CheckCatalog {
    /// LC2 Peer 1: AI sessions in the menu bar (FR-TERM-83 to 86, 89), secure input (FR-TERM-88) and the coordinator's
    /// default hub (FR-TERM-90). Every AI tool here is the harness's stub (`AgentStubKind`, `stubs/bin/claude|codex`),
    /// never the real `claude` or `codex`.
    internal static let lcTwoAIChecks: [CheckDefinition] = [
        CheckDefinition(id: "L2.ai.stub", title: "AI tool stubs run in the copy's terminal", expected: """
        In a Kite-engine tab of in-sync, PATH is extended with the stubs' folder: claude and codex resolve to the \
        stubs. The claude stub starts (banner shown, its process under the copy, the rail tile says "Claude running"), \
        follows its cues (busy title on the pill, the permission question) and ends on the quit cue with the shell \
        answering; the codex stub starts (tile "Codex running") and ends after Ctrl-C twice. No process of the copy's \
        tree holds an internet socket while they run.
        """),
        CheckDefinition(id: "L2.ai.icon", title: "Menu bar icon and its label follow the sessions", expected: """
        With "Show AI sessions in the menu bar" on (the default) the copy has one status item: its VoiceOver label \
        reads "<app>: no AI sessions" and the panel says "No AI sessions running"; with a claude stub running "1 AI \
        session"; after the stub's bell in a tab not shown "1 AI session, 1 needs you". Switching the setting off \
        removes the item, on brings it back.
        """, manualParts: [
            "the icon's three template images (idle, working, attention) in the menu bar, light and dark: drawn, "
                + "judged on the status item crops",
        ]),
        CheckDefinition(id: "L2.ai.rows", title: "Menu bar rows per session, grouped and ordered", expected: """
        Stubs: alpha (claude, busy) and gamma (codex, quiet) in in-sync, beta (claude, rang its bell while not shown) \
        in ahead, plus a plain shell tab. The panel lists exactly three rows, Needs-you first: beta (Claude Code in \
        ahead, Needs you), then alpha (Working) and gamma (Codex, Idle) in tab order; each row has its time and \
        "branch main"; both group headers show; the item's label says "3 AI sessions, 1 needs you".
        """, manualParts: [
            "chip colours, the hover plate and the layout of the rows: drawn, judged on the panel crop",
        ]),
        CheckDefinition(id: "L2.ai.keys", title: "Menu bar panel: arrow keys and Return land on the tab", expected: """
        Same sessions as L2.ai.rows. Open the panel, Down four times (first, second, third, stays at the last) and \
        Return: the panel closes and in-sync shows with gamma's tab selected. Open again, Up four times (last, then \
        up to the first, stays) and Return: ahead shows with beta's tab selected. Open again, Escape: it closes and \
        nothing else changes.
        """, manualParts: [
            "the focused row's hover plate while moving: drawn, judged on the panel crops",
        ]),
        CheckDefinition(id: "L2.ai.facts", title: "Menu bar facts from the AI tool's own files", expected: """
        Needs you with its reason (Waiting: permission), Error after an API error, the context bar and the model \
        name, read from the tool's local session files (FR-TERM-89).
        """, requirement: .notRun(factsReason)),
        CheckDefinition(id: "L2.ai.inactive", title: "Menu bar while Kite is not active", expected: """
        With another app in front: opening the panel does not activate Kite or take the keyboard from that app; rows \
        show their hover plate under the pointer; a click outside closes the panel and focus stays where it was.
        """, requirement: .needsPerson(inactiveReason)),
        CheckDefinition(id: "L2.sec.prompt", title: "Secure input at a password prompt", expected: """
        In a Kite-engine tab of in-sync, read -s waits for a password: the pill shows the lock ("Secure input on") \
        and Secure Event Input is on, held by the copy's PID (read by the harness). After Return the prompt ends, \
        the lock is gone and Secure Event Input is off.
        """),
        CheckDefinition(id: "L2.hub.default", title: "Coordinator without a hub uses Documents/Kite Hub", expected: """
        With no hub folder stored, Window > Coordinator creates Documents/Kite Hub with the template, stores it and \
        starts the coordinator there (FR-TERM-90).
        """, requirement: .notRun(hubReason)),
        CheckDefinition(id: "L2.hub.notice", title: "Coordinator hub notice in the hub window", expected: """
        A stored hub folder that is gone or is a project is replaced by the default hub and named once in the hub \
        window's banner (CoordinatorHubNotice), EN and VI.
        """, requirement: .notRun(hubReason)),
        // LC2 Peer 4. The glyph is picked in App/Views/Terminal/TabStrip/TerminalTabButton.swift:142
        // (`TerminalPillMark.resolve(…, isClaude: agent != nil)`: any agent, Codex too, resolves to `.claude`;
        // App/Models/Terminal/TabStrip/TerminalPillMark.swift:21)
        // and :168-169 (`case .claude: Image(systemName: SymbolName.claudeSparkle)`); only the label tells Codex
        // apart (App/Models/Terminal/TabStrip/TerminalPillAgentMarks.swift:37, `terminal.tab.codex`).
        CheckDefinition(id: "L2.ai.codexPill", title: "A Codex tab's pill shows the Codex mark", expected: """
        In in-sync, tab 1 runs the claude stub and tab 2 the codex stub; tab 3, a plain shell, is selected. Tab 2's \
        pill says "Codex running" and its leading mark is the Codex mark, not Claude Code's sparkle: its glyph, cut \
        from the window crop at the mark's place, does not match the glyph of tab 1's pill ("Claude running"). AX \
        exposes the mark's label only, not its symbol, so the glyph is compared on the crop.
        """),
    ]

    /// Why L2.ai.facts cannot run: the copy reads the tool's files from the resolved login-shell environment, which the
    /// harness cannot point at the fixtures without writing into the PO's real folders.
    static let factsReason = """
    not run safely: the copy reads Claude Code's and Codex's session files from CLAUDE_CONFIG_DIR / CODEX_HOME of its \
    login-shell environment, else ~/.claude and ~/.codex (AgentConfigDirectories). That environment starts from a \
    clean base (HOME from the account record, nothing from the copy's launch environment, \
    LoginShellBaseEnvironment) and is built by the PO's startup files, and a tab's own exports do not reach it, so \
    a stub cannot point it into the fixtures; its pid file would have to go into the PO's real ~/.claude/sessions
    """

    /// Why the hub checks cannot run.
    static let hubReason = """
    not run safely: the default hub is FileManager's Documents folder, which does not follow HOME (a child process \
    with HOME changed still got the account's Documents: probe in docs/slp/reports/LC2-peer-1.md), so the check \
    would create Kite Hub in the PO's real Documents; and the coordinator types `claude --name agent-tong` into a \
    new tab whose PATH comes from the PO's login shell, which would start the real claude
    """

    /// Why L2.ai.inactive needs a person.
    static let inactiveReason = """
    needs Kite inactive: the harness may not make another app frontmost (Lead's rule) and cannot observe hover or \
    an outside click without moving the real mouse
    """
}

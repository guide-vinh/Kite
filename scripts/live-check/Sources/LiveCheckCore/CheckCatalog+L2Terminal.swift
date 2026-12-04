import Foundation

extension CheckCatalog {
    /// The LC2 checks of what landed since 11-11 outside the AI area (brief LC2-p2): the "New output" pill
    /// (FR-TERM-87, KX-05), the scrollback keys (FR-TERM-39, KX-03), single-file open (FR-PRJ-11, SFO) and Run &
    /// Problems (FR-RUN-05…09, S47). Fixtures: `in-sync` and the folders under `lc2/` the checks make
    /// (`L2Fixtures`).
    static let lc2TerminalChecks: [CheckDefinition] = lc2TermChecks + lc2FileChecks + lc2RunChecks

    private static let lc2TermChecks: [CheckDefinition] = [
        CheckDefinition(id: "L2.term.pill", title: "\"New output\" pill while reading the scrollback", expected: """
        Kite engine, in-sync: print more than a screen, scroll up a page (⌘PgUp), then more output arrives: a \
        "New output" button shows at the bottom centre of the terminal (help "Scroll to the bottom to see the new \
        output") and the view stays put; pressing it returns to the live bottom (the newest line in view), hides \
        it and keeps the keyboard in the terminal. Output that arrives while the view is at the bottom shows no pill.
        """, manualParts: [
            "the pill's drawing (capsule, arrow, fade-in, the real pointer's cursor over it): judged on the "
                + "screenshot; its AX frame (bottom centre of the terminal) is checked",
        ]),
        CheckDefinition(id: "L2.term.keys", title: "Scrollback keys and View menu items", expected: """
        Kite engine, in-sync, 400 numbered lines: ⌘PgUp moves the view up one screen less one line, ⌘PgDn back to \
        the bottom, ⌘Home to the oldest line (a further ⌘PgUp moves nothing), ⌘End back to live; View > Scroll Page \
        Up / Scroll Page Down / Scroll to Top / Scroll to Bottom do the same and show ⌘⇞ ⌘⇟ ⌘↖ ⌘↘. While less shows \
        the alternate screen the items are disabled and ⌘PgUp moves nothing; with the editor focused they are disabled.
        """),
    ]

    private static let lc2FileChecks: [CheckDefinition] = [
        CheckDefinition(id: "L2.sfo.inProject", title: "Open a file of another window's project by path", expected: """
        lc2/sfo/notes and lc2/sfo/other open (other shown); open -a <copy path> lc2/sfo/notes/alpha.txt: notes \
        becomes the shown project, the window title is "alpha.txt — notes", an editor tab alpha.txt shows the file \
        and its tree row is selected.
        """, manualParts: [
            "the same file dropped on the Dock icon: needs the real mouse (the drop reaches the same "
                + "KiteAppDelegate open path as open -a)",
        ]),
        CheckDefinition(id: "L2.sfo.outside", title: "Open a file outside every project", expected: """
        lc2/sfo/notes open; open -a <copy path> lc2/sfo/loose/loose.txt (loose is a repository no project holds, as \
        from Finder's "Open With"): loose opens as a project of its own and is shown (title "loose.txt — loose"), \
        the file in an editor tab; notes stays open; the Welcome window stays hidden.
        """),
        CheckDefinition(id: "L2.sfo.noWindow", title: "Open a file with no project window", expected: """
        No project open; open -a <copy path> lc2/sfo/solo/solo.txt: its folder solo opens as a project and the file \
        shows in an editor tab (title "solo.txt — solo").
        """, manualParts: [
            "a file directly in the home folder, a volume root or / is refused with the Welcome banner: the agent "
                + "never writes outside build/live-check, so a person tries it with a file of their own",
        ]),
        CheckDefinition(id: "L2.sfo.several", title: "Several files open in turn, the last active", expected: """
        lc2/sfo/notes open; alpha.txt, beta.txt and gamma.txt handed over in one open: three editor tabs in that \
        order and gamma.txt is the one shown (title "gamma.txt — notes").
        """),
        CheckDefinition(id: "L2.sfo.unreadable", title: "An unreadable file gives a readable error", expected: """
        lc2/sfo/notes open; lc2/sfo/loose/locked.txt made unreadable and handed over: the project window shows the \
        banner "The file “~/…/locked.txt” could not be read." (the path handed over), no editor tab opens; Dismiss removes the banner.
        """),
        CheckDefinition(id: "L2.sfo.panel", title: "File > Open File… (⌥⌘O)", expected: """
        File menu: "Open File…" right after "Open Folder…", shortcut ⌥⌘O. lc2/sfo/notes open; ⌥⌘O shows a panel \
        ("Choose files to open in the editor."); Cancel closes it and opens nothing; ⌥⌘O again, go to \
        lc2/sfo/notes/beta.txt, Open: the file shows in notes (title "beta.txt — notes").
        """),
        CheckDefinition(id: "L2.sfo.reveal", title: "A repository file opens its repository, revealed", expected: """
        lc2/sfo/notes open; open -a <copy path> lc2/sfo/repo/src/app/config.json (repo is a repository no project \
        holds): repo opens as a project and is shown (title "config.json — repo"), the Welcome window stays hidden, \
        and the tree shows src and app expanded with config.json selected and in view.
        """),
        CheckDefinition(id: "L2.sfo.cold", title: "A file opens the app at launch", expected: """
        No project open, the copy quit, then launched with lc2/sfo/repo/src/app/config.json (open -a with the app \
        not running): repo opens as the only project with the file (title "config.json — repo"), the Welcome window \
        stays hidden, and the tree reveals config.json (src and app expanded, selected, in view).
        """),
    ]

    private static let lc2RunChecks: [CheckDefinition] = [
        CheckDefinition(id: "L2.run.tasks", title: "Run segment lists a task and runs it", expected: """
        lc2/run-sample (a Makefile with "check: ## Print sample compiler lines"), Kite engine: View > Tool Windows \
        > Run shows Tasks with the Make group and a row "check" (value "Print sample compiler lines"); its action \
        "Run “check” in a new terminal tab" opens one more terminal tab whose shell runs make check and prints the \
        script's three compiler-style lines.
        """),
        CheckDefinition(id: "L2.run.problems", title: "Problems of the run and Run Again", expected: """
        After running "check": the Problems summary reads "check — Failed (exit 2) · Errors: 1, warnings: 2" (or, \
        without shell integration, Read Output lists them: "Read from the output"); three problem rows labelled \
        "Error, Main.swift 3:5, …", "Warning, Main.swift 6:9, …", "Warning, Gone.swift 2:1, …" with the gone file's \
        row saying "This file was not found in the project."; Run Again runs it in the same tab (no new tab).
        """, manualParts: [
            "the severity glyph colours (red error, orange warning) and the dimmed unresolved row: drawing, "
                + "judged on the screenshot",
        ]),
        CheckDefinition(id: "L2.run.open", title: "A problem opens the editor at its line", expected: """
        After running "check": a click on "Error, Main.swift 3:5, …" opens Sources/Main.swift (title "Main.swift — \
        run-sample") with the caret at line 3, column 5; the warning row opens it at 6:9; a click on the Gone.swift \
        row opens nothing.
        """),
    ]
}

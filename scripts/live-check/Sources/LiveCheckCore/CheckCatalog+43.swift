import Foundation

extension CheckCatalog {
    /// The nine live-check steps of `docs/slp/reports/43-terminal-daily-polish.md` (terminal daily polish), as
    /// 43.1–43.9; fixture projects of this harness (`in-sync`, `ahead`, `projects/p1`) and folders the checks make.
    static let stepFortyThreeChecks: [CheckDefinition] = [
        CheckDefinition(id: "43.1", title: "Claude Code's ⎿ in both engines", expected: """
        Run claude in a terminal tab (default engine, default font): the "⎿" before tool results is a full-height \
        corner joined to the line above. Switch Settings > Terminal engine to Kite: same. The claude here is the \
        harness's stub, which prints a tool line with "⎿" under "⏺ Read(README.md)" in its banner.
        """, manualParts: [
            "the ⎿ join (a full-height corner joined to the line above) in both engines: drawing, judged on the "
                + "screenshots of the claude stub's banner, which prints the same ⎿ tool-result line Claude Code does",
        ]),
        CheckDefinition(id: "43.2", title: "Unselected tab titles while Kite is not frontmost", expected: """
        Open three tabs; click another app so Kite is not frontmost: unselected tab titles stay readable (not faded).
        """, manualParts: [
            "titles readable while another app is frontmost: the agent never moves focus to another app; the "
                + "screenshots show the project window not key (Settings in front) as a stand-in, judged by a person",
        ]),
        CheckDefinition(id: "43.3", title: "Tab title without the shell's name", expected: """
        A tab running zsh in folder Packages shows "Packages", not "zsh — Packages"; hover shows the full title.
        """),
        CheckDefinition(id: "43.4", title: "Rename a terminal tab", expected: """
        Double-click a tab: a field opens with the name selected; type "server", Return: the tab says "server". Run \
        printf '\\e]2;other\\a': it stays "server". Restart the shell (exit, Restart): still "server". Double-click, \
        clear the field, Return: back to the automatic title. Escape cancels; right-click > Rename Tab… works.
        """),
        CheckDefinition(id: "43.5", title: "Terminal tabs come back after a relaunch", expected: """
        Three tabs, cd into different folders, rename one, select the second; quit and relaunch: the same three \
        tabs, names and selection, each shell in its folder, fresh (no old output). Settings > General > Restore \
        terminal tabs off, relaunch: one tab in the project root.
        """),
        CheckDefinition(id: "43.6", title: "Overflow buttons on both sides", expected: """
        Narrow the window until tabs overflow; select the last tab: the button shows "«N" and its menu lists the \
        hidden left tabs; select a middle tab: "»N" with the total, its menu lists both sides with a divider.
        """, manualParts: [
            "the drawn chevron and number («N / »N): drawing; the AX label names the side(s) and the count",
        ]),
        CheckDefinition(id: "43.7", title: "Watcher banner path and Retry", expected: """
        Make the project folder unwatchable (if reproducible) or check a Vietnamese copy: the banner path reads \
        "~/…/Kite" without a trailing slash, does not split inside the quotes, and Retry clears the banner when \
        watching works again; files created meanwhile appear in the tree.
        """, manualParts: [
            "the path does not split inside the quotes when the banner wraps: drawing (the AX text shows the word "
                + "joiners that forbid it)",
        ]),
        CheckDefinition(id: "43.8", title: "Gap after the zoom button with the sidebar hidden", expected: """
        Hide the sidebar with the rail shown: the zoom button keeps a gap before the editor card.
        """, manualParts: [
            "the gap as drawn up to the editor card's edge: the editor tab band's frame is the AX stand-in for it",
        ]),
        CheckDefinition(id: "43.9", title: "Status tooltips, also in Vietnamese", expected: """
        Hover the rail tile with a dot / the expanded row glyphs / switcher glyphs: tooltips say what each means \
        ("Terminal bell rang", "12 uncommitted changes", …), in Vietnamese with the VI setting.
        """, manualParts: [
            "the tooltips of the expanded rail rows' glyphs and of the switcher rows' glyphs: hidden from "
                + "Accessibility (the rows' values say the same), so a person hovers them",
        ]),
    ]
}

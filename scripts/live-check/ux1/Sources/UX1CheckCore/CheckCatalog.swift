import Foundation

/// L1–L16: the audit's plan (L1–L9) with the pass rules the Peer reports updated, plus their new rows (L10–L16;
/// L14 holds P4's and P6's tooltip rows, L15 and L16 P6's rows).
public enum CheckCatalog {
    public static let budget = "\(Int(Limits.clickBudgetMillis)) ms"
    public static let flickerNeed = "a person or a 60 fps window recording to see a blank or default-layout frame"
        + " (the tool does not record video)"
    public static let editorCloseNeed = "a person for the editor strip's repeated × clicks: the editor tab's close "
        + "button is hidden from AX (EditorTabButton, the tab's named Close action), so its point is not readable"
    public static let narrowNeed = "a person to narrow the sidebar or a card until a row's name is cut, and see "
        + "that its tooltip then shows (the tool reads only the full-text case)"
    public static let chevronNeed = "a person for the folder chevron double click (the chevron's hit area is not in "
        + "AX): it must only expand"
    public static let cursorNeed = "a person to see the cursor shape and the hover highlight (not in AX)"

    public static let all: [CheckSpec] = [
        CheckSpec(
            id: "L1", title: "switch time, kept scroll and selection", covers: ["UX1-01", "UX1-04"],
            session: .oneWindow,
            steps: "Projects A and B in one window. In A scroll the tree and select a row. Click B's rail tile, then "
                + "A's: \(Limits.switchesPerDirection) switches each way, each timed from the click to the window "
                + "title naming the target. S2 repeats the timing across two windows.",
            pass: "Every switch on the first click; median \(budget) or less each way; A's tree scroll offset and "
                + "selected row the same after the switches.",
            needs: [flickerNeed]
        ),
        CheckSpec(
            id: "L2", title: "keyboard owner after a switch", covers: ["UX1-02"], session: .oneWindow,
            steps: "In A give the keyboard to the editor (click in the text), switch to B and back, type \"zz\". "
                + "Repeat with a tree row and with the commit field. Then with no editor tab and the terminal hidden.",
            pass: "The owner after the switch is the one before; \"zz\" reaches it and not A's terminal. Fallback: "
                + "the shown sidebar list has the keyboard."
        ),
        CheckSpec(
            id: "L3", title: "keyboard with no editor tab", covers: ["UX1-03"], session: .oneWindow,
            steps: "No file open: Files key twice; Files key then Esc; Changes key then Esc; click the terminal, "
                + "Terminal key (hides it).",
            pass: "After each, the keyboard is with the terminal (or the shown list when the terminal is hidden), "
                + "never nobody; \"zz\" typed reaches the terminal where it should."
        ),
        CheckSpec(
            id: "L4", title: "clicks outside cards", covers: ["UX1-05", "UX1-06"], session: .oneWindow,
            steps: "a) branch popup open, click a non-selected pill; b) branch popup open, click the terminal; "
                + "c) branch popup open, click the branch button; d) Command History open, click the editor; "
                + "e) Quick Open open, Esc, click the terminal \(Int(Timing.clickAfterEsc * 1000)) ms later; "
                + "f) Quick Open open, click a pill; g) branch popup, click its field "
                + "\(Int(Timing.clickDuringAppear * 1000)) ms after it opens (P3's seen defect).",
            pass: "a) closed and the pill selected with one click; b) closed, terminal has the keyboard; c) closed and "
                + "stays closed; d) closed, editor has the keyboard; e) terminal has the keyboard; f) Quick Open closed "
                + "but the pill NOT selected (centred cards stay modal); g) the card stays open."
        ),
        CheckSpec(
            id: "L5", title: "moving targets", covers: ["UX1-07", "UX1-08"], session: .oneWindow,
            steps: "A shell loop rewrites the tab title every \(Timing.titleRewriteSeconds) s. Click \"+\" "
                + "\(Limits.plusClicks) times at the point it had. Close \(Limits.repeatedClicks) non-selected tabs by "
                + "clicks at one point; stage \(Limits.repeatedClicks) rows by clicks at one point. Hover rule: hover "
                + "\(Timing.hoverHold) s then click a pill; fast sweep then click a pill. P4: with the pointer resting "
                + "in the strip, pill frames across title changes.",
            pass: "\(Limits.plusClicks)/\(Limits.plusClicks) \"+\" hits; every repeated click closes / stages (git "
                + "index is the judge), none selects; the hover-rule clicks select with one click; pill frames do not "
                + "move while the pointer rests in the strip.",
            needs: [editorCloseNeed]
        ),
        CheckSpec(
            id: "L6", title: "first click after an app switch", covers: ["UX1-12"], session: .oneWindow,
            steps: "The tool activates itself (the other app), then one click each on: a non-selected pill, \"+\", "
                + "a rail tile, a tree row (and the empty right part of a row), a Changes row; then on the terminal and "
                + "on the editor text (P6, L-P6-1).",
            pass: "Pill selected, tab opened, project switched, rows selected with one click; a click on the terminal "
                + "or the editor only brings the window forward: no typed text, no caret move, no selection. macOS 15 or "
                + "later (on macOS 14 the chrome rows are recorded, not judged)."
        ),
        CheckSpec(
            id: "L7", title: "stage latency and rollback; Find in Files", covers: ["UX1-09", "UX1-19"],
            session: .oneWindow,
            steps: "Large fixture (\(Limits.largeRepoFiles) files, \(Limits.largeRepoChanged) changed): click a row's "
                + "Stage. Then with .git/index.lock present, stage another row. Find in Files: type one character.",
            pass: "The row is in Staged \(budget) or less after the click; with the lock it moves back and the "
                + "stage error shows; \"Searching…\" shows \(budget) or less after the keystroke."
        ),
        CheckSpec(
            id: "L8", title: "New AI Session", covers: ["UX1-10"], session: .oneWindow,
            steps: "S1: `claude` only an alias in the fixture login shell; click New AI Session. S3: no `claude`; click.",
            pass: "S1: tab visible \(budget) or less after the click; the alias runs once the probe answers. S3: tab "
                + "visible at once, the not-found notice shows, nothing typed."
        ),
        CheckSpec(
            id: "L9", title: "editor Info card", covers: ["UX1-11"], session: .oneWindow,
            steps: "a) open Info, click in the editor text once, type; b) open, click Info; c) open, Esc; "
                + "d) open, the tool activates itself (⌘-Tab away).",
            pass: "a) card gone, caret placed, \"zz\" in the editor; b) closed and stays closed; c) closed, editor keeps "
                + "the keyboard; d) closed."
        ),
        CheckSpec(
            id: "L10", title: "keys during a branch switch", covers: ["UX1-18"], session: .oneWindow,
            steps: "A post-checkout hook holds the switch \(Timing.heldSwitchSeconds) s. Switch branch, then press the "
                + "Files key and the New Terminal Tab key. Then a refused switch (a dirty file the target overwrites).",
            pass: "When git ends one tab opens and Files is unchanged (⌘T came last). Refused: the card stays, HEAD, "
                + "tabs and Files unchanged."
        ),
        CheckSpec(
            id: "L11", title: "keyboard after a commit", covers: ["UX1-17"], session: .oneWindow,
            steps: "Click the terminal, click the commit field, type a message, ⌘↩. Then with a commit-msg hook that "
                + "fails.",
            pass: "Success: the terminal has the keyboard. Hook failure: the field keeps it and the failure card shows."
        ),
        CheckSpec(
            id: "L12", title: "menus act on the shown project", covers: ["UX1-01"], session: .oneWindow,
            steps: "With B shown: New Terminal Tab key, then Close Tab key with B's terminal focused, Git > Commit…; "
                + "switch to A and count its tabs.",
            pass: "B's tab count +1 then back; A's unchanged; Git > Commit… gives B's commit field the keyboard.",
            needs: [cursorNeed]
        ),
        CheckSpec(
            id: "L13", title: "cross-window switch frame", covers: ["UX1-04"], session: .twoWindows,
            steps: "Two windows of different sizes (AX resize of the second). From the first, click the second "
                + "window's project tile.",
            pass: "The second window comes forward with the first's frame (±\(Int(Limits.frameTolerance)) pt).",
            needs: ["signposts or a person to see that the terminal is not redrawn twice when sizes already match"]
        ),
        CheckSpec(
            id: "L14", title: "tooltips only when they add; branch cursor", covers: ["UX1-15", "UX1-13"],
            session: .oneWindow,
            steps: "Read AX help (the native tooltip) of short pills, the branch button, Changes rows, a root-level "
                + "editor tab, a tree row, a Quick Open row, a branch popup row and a Command History row; give the "
                + "selected pill a long title (printf in its shell) and read it again; run a two-line command and read "
                + "its Command History row (P4, P6 L-P6-3).",
            pass: "No help on text shown in full; help on the truncated long pill title and on the multi-line command.",
            needs: [cursorNeed, narrowNeed]
        ),
        CheckSpec(
            id: "L15", title: "row click to selection, no gesture delay", covers: ["UX1-14"], session: .oneWindow,
            steps: "In the key window click \(Limits.paceRows) tree rows, then the \(FixturePlan.changedFiles.count) Changes rows, one after "
                + "another at a normal pace (\(Timing.normalPace) s); each timed to the row's AX selection. Double click a "
                + "tree file row and a Changes row (P6, L-P6-2; hosted test: about 42 ms).",
            pass: "Median \(budget) or less per list, every click selects; each double click leaves a permanent editor tab "
                + "(not \", preview\").",
            needs: [chevronNeed]
        ),
        CheckSpec(
            id: "L16", title: "pill double click renames", covers: ["UX1-12"], session: .oneWindow,
            steps: "In the key window double click a pill; then, with the tool frontmost (another app), double click "
                + "a pill (P6, L-P6-4).",
            pass: "Key window: the rename field shows with the name selected. From another app: renames or only "
                + "selects, both accepted; the tool records which."
        ),
    ]

    public static func spec(_ id: String) -> CheckSpec? {
        all.first { $0.id == id }
    }
}

import Foundation

extension CheckCatalog {
    /// S–Z of `kiem-tra.sh`: editor essentials, Markdown preview and the image viewer, on `editor-sample`.
    static let editorChecks: [CheckDefinition] = [
        CheckDefinition(id: "S", title: "Brackets", expected: """
        In project editor-sample open Sample.swift. On an empty line type foo( → it becomes foo() with the caret in \
        between; type ) → the caret steps over it, no bracket is added. Inside the string "value (in a string)" \
        type ( → it is not closed. Put the caret right after ): both brackets get a frame. Then ⌘Z removes what \
        was typed.
        """, manualParts: ["both brackets get a frame with the caret after ): drawing, not observable by AX"]),
        CheckDefinition(id: "T", title: "Soft wrap", expected: """
        View > Soft Wrap in Sample.swift: the longLine line wraps inside the frame, no text lies under the \
        line-number column. Switch to another tab and back: it is kept. Settings > Editor has a default for Soft wrap.
        """),
        CheckDefinition(id: "U", title: "Show whitespace", expected: """
        View > Show Whitespace in Sample.swift: spaces become dots, the tab (the return line) an arrow, dimmed. In \
        Light and Dark: visible in both. Then turn it off.
        """, manualParts: [
            "spaces as dots and the tab as an arrow, dimmed, visible in Light and Dark: drawing, not observable by AX "
                + "(screenshots)",
        ]),
        CheckDefinition(id: "V", title: "Multiple carets", expected: """
        In Sample.swift ⌥-click the start of three lines and type abc: the text shows in all three places; ⌘Z \
        removes it in one step; Escape leaves one caret. Select the word value, press ⌃G (JetBrains) / ⌥⌘E \
        (classic) a few times: the next occurrences of value are added one by one.
        """),
        CheckDefinition(id: "W", title: "Code folding", expected: """
        Hover the line-number column of Sample.swift: arrows show. Click the arrow at func describe: the block \
        folds to "⋯"; click "⋯": it opens. Fold All, then Unfold All (JetBrains ⇧⌘- / ⇧⌘=, classic ⌥⇧⌘← / ⌥⇧⌘→) \
        both work. Fold func describe again, ⌘F for hidden: the block opens by itself.
        """, manualParts: ["arrows show while hovering the line-number column: hover needs the real mouse"]),
        CheckDefinition(id: "X", title: "Clean up on save", expected: """
        Settings > Editor: turn on both On save boxes. Add a few spaces at the end of a line in Sample.swift and in \
        README.md, ⌘S each: the Swift file loses the spaces, the Markdown file keeps them; both get a final empty \
        line. ⌘Z undoes the clean-up step. Then turn both On save boxes off again.
        """),
        CheckDefinition(id: "Y", title: "Markdown preview", expected: """
        Open README.md of editor-sample, press ⇧⌘V: the preview shows beside it; typing updates the preview and the \
        caret stays in the editor. The striped image (stripes.png) shows; the remote image shows "Build status \
        (image not loaded)". Click the Guide link: docs/guide.md opens. Click the Website link: a confirmation \
        asks first; press Cancel (no browser opens).
        """),
        CheckDefinition(id: "Z", title: "Image viewer", expected: """
        Click stripes.png in the file tree: the image fits the frame, with "640 × 400 pixels". Zoom in, zoom out, \
        1:1 and Fit all work; the image is view-only and cannot be edited.
        """, manualParts: ["the image fits the frame: drawing, not observable by AX (screenshot)"]),
    ]

    /// Steps 7 and 8 of the step 42 report's live-check steps (A and B there are in-sync and ahead here).
    static let stepFortyTwoChecks: [CheckDefinition] = [
        CheckDefinition(id: "42.7", title: "Terminal divider in a tall window", expected: """
        Drag the terminal divider far up in a tall window: it passes the old 600 pt and stops above the editor's \
        minimum height.
        """),
        CheckDefinition(id: "42.8", title: "Close Project with a running process", expected: """
        With sleep running in ahead, right-click its rail tile > Close Project: the question says "this project"; \
        Terminate: the window shows in-sync.
        """),
    ]
}

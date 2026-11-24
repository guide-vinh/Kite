/// The English titles and Accessibility labels the editor-group checks look for, each with its source (string table
/// and key in `App/Resources/*.xcstrings` or `Packages/EditorKit/Sources/EditorKit/Resources`). The copy runs in the
/// system language; these hold for English (the user's first language: `en-VN`). A check that cannot find one fails
/// with the label it looked for, so a renamed label shows up as a finding, never as a pass.
enum EditorLabels {
    // Menus (main menu, `App/Commands`)
    static let fileMenu = "File"
    static let editMenu = "Edit"
    static let viewMenu = "View"
    static let windowMenu = "Window"
    static let save = "Save" // Editor editor.menu.save
    static let close = "Close" // Editor editor.tab.menu.close
    static let undo = "Undo"
    static let find = "Find…" // Editor editor.menu.find
    static let softWrap = "Soft Wrap" // Editor editor.menu.softWrap
    static let showWhitespace = "Show Whitespace" // Editor editor.menu.showWhitespace
    static let foldAll = "Fold All" // Editor editor.menu.foldAll
    static let unfoldAll = "Unfold All" // Editor editor.menu.unfoldAll
    static let markdownPreview = "Markdown Preview" // Preview preview.menu.markdownPreview
    static let selectNextOccurrence = "Select Next Occurrence" // Editor editor.menu.selectNextOccurrence
    static let nextTab = "Show Next Tab" // Editor editor.menu.nextTab
    static let previousTab = "Show Previous Tab" // Editor editor.menu.previousTab
    static let settingsItem = "Settings…" // the app menu's system item

    // Editor (EditorKit Localizable)
    static let editorTextArea = "Editor" // editor.accessibility.textView
    static let lineNumbers = "Line numbers" // editor.accessibility.lineNumbers
    static let diffText = "Diff text" // editor.accessibility.diffText

    // Questions
    static let dontSave = "Don't Save" // Editor editor.dialog.dontSave
    static let terminate = "Terminate" // Terminal terminal.terminate.confirm
    static let cancel = "Cancel" // Preview preview.link.cancel

    // Settings (Settings table)
    static let settingsTabEditor = "Editor" // settings.tab.editor
    static let settingsTabAppearance = "Appearance" // settings.tab.appearance
    static let settingsTabKeymap = "Keymap" // settings.tab.keymap
    static let trimTrailingWhitespace = "Trim trailing whitespace" // settings.editor.trimTrailingWhitespace
    static let finalNewline = "Ensure final newline" // settings.editor.finalNewline
    static let softWrapDefault = "Soft wrap by default" // settings.editor.softWrap
    static let showWhitespaceSetting = "Show whitespace" // settings.editor.showWhitespace
    static let autoClose = "Auto-close brackets and quotes" // settings.editor.autoClose
    static let textSize = "Text size" // settings.appearance.textSize
    static let extraLarge = "Extra Large" // settings.appearance.textSize.extraLarge
    /// settings.appearance.textSize.small / .medium / .large / .extraLarge, in `UITextSize` order.
    static let textSizeOptions = ["Small", "Medium", "Large", extraLarge]
    /// The options of each segmented picker the checks drive, to find a picker that does not carry its label.
    static let segmentOptions = [textSize: textSizeOptions]

    // Git (Git and Workspace tables)
    static let changesTab = "Changes" // Workspace sidebar.tab.changes ("Changes (%@)" with a count)
    static let amend = "Amend" // Git git.commit.amend
    static let amendQuestion = "Amend the last commit?" // Git git.commit.amend.confirm.title
    static let commitMessage = "Commit message" // Git git.commit.placeholder (the field's label)

    // Preview (Preview table)
    static let markdownPreviewGroup = "Markdown preview" // preview.markdown.label
    static let imagePreview = "Image preview" // preview.image.label
    static let zoomIn = "Zoom In" // preview.image.zoomIn
    static let zoomOut = "Zoom Out" // preview.image.zoomOut
    static let actualSize = "Actual Size" // preview.image.actualSize
    static let zoomToFit = "Zoom to Fit" // preview.image.fit
    static let imageNotLoadedSuffix = "(image not loaded)" // preview.markdown.imageNotLoaded
    static let webLinkQuestionPrefix = "Open " // preview.link.webTitle "Open %@ in your browser?"
    static let webLinkQuestionSuffix = "in your browser?"

    /// The window title of a project with an active tab: "<file> — <project>" (Editor editor.window.title).
    static func windowTitle(file: String, project: String) -> String {
        "\(file) — \(project)"
    }
}

import Foundation

/// The copy's English texts the LC2 terminal, single-file-open and Run checks (`L2.term.*`, `L2.sfo.*`, `L2.run.*`)
/// rely on, copied from the app's string catalogs (each line names its table and key). The copy runs English.
public enum L2Labels {
    // MARK: New output pill (TerminalKit `Localizable.xcstrings`, FR-TERM-87)

    /// `terminal.newOutput.title`: the pill's accessibility label (an AX button while shown).
    public static let newOutputTitle = "New output"
    /// `terminal.newOutput.help`: the pill's tooltip and accessibility help.
    public static let newOutputHelp = "Scroll to the bottom to see the new output"

    // MARK: Scrollback items (App `Terminal.xcstrings`, FR-TERM-39)

    public static let viewMenu = "View"
    /// `terminal.menu.scrollbackPageUp` / `…PageDown` / `…Top` / `…Bottom`, in this order in the View menu.
    public static let scrollPageUp = "Scroll Page Up"
    public static let scrollPageDown = "Scroll Page Down"
    public static let scrollToTop = "Scroll to Top"
    public static let scrollToBottom = "Scroll to Bottom"
    /// `terminal.menu.needsTerminalFocus`: the items' help while no terminal has the keyboard.
    public static let needsTerminalFocus = "Click in a terminal first"
    /// `terminal.menu.needsMainScreen`: the items' help while the focused terminal shows the alternate screen.
    public static let needsMainScreen = "A full-screen program has no scrollback"

    // MARK: Open File… (App `Localizable.xcstrings`, FR-PRJ-11)

    public static let fileMenu = "File"
    /// `menu.openFolder` and `menu.openFile`, in this order in the File menu.
    public static let openFolderItem = "Open Folder…"
    public static let openFileItem = "Open File…"
    /// `panel.openFile.prompt`: the file panel's default button.
    public static let openFilePrompt = "Open"
    /// `panel.openFile.message`: the file panel's message.
    public static let openFileMessage = "Choose files to open in the editor."
    /// NSOpenPanel's own Cancel button (AppKit, English UI).
    public static let panelCancel = "Cancel"

    /// `error.file.unreadable`: the banner for a file that cannot be read; the path as `FileOpenError.displayPath`
    /// shows it (the path handed over, abbreviated with `~`).
    public static func unreadable(shownPath: String) -> String {
        "The file “\(shownPath)” could not be read."
    }

    /// The end of `error.file.unreadable`, to report what a banner said when it was not the expected text.
    public static let readFailure = "could not be read"

    /// `FileOpenError.displayPath`: a path with the home folder written as `~`.
    public static func displayPath(_ path: String) -> String {
        (path as NSString).abbreviatingWithTildeInPath
    }

    /// `error.dismiss`: the error banner's × button.
    public static let dismiss = "Dismiss"

    /// `editor.window.title`: a project window's title while a file is shown.
    public static func windowTitle(file: String, project: String) -> String {
        "\(file) — \(project)"
    }

    // MARK: Run segment (App `Workspace.xcstrings` and `Run.xcstrings`, FR-RUN-05…09)

    /// `menu.view.toolWindows` > `toolWindow.run`: View > Tool Windows > Run (⌘4).
    public static let runToolWindowMenu = ["View", "Tool Windows", "Run"]
    /// `run.tasks.title` and `run.problems.title`: the two section headers.
    public static let tasksTitle = "Tasks"
    public static let problemsTitle = "Problems"
    /// `run.group.make`: the Makefile group's header.
    public static let makeGroup = "Make"
    /// `run.problems.runAgain` / `run.problems.readOutput`: the Problems header's and the integration note's buttons.
    public static let runAgain = "Run Again"
    public static let readOutput = "Read Output"
    /// `run.problems.needsIntegration`: shown when the run tab has no shell integration.
    public static let needsIntegration =
        "Automatic problems need shell integration (zsh). You can read the tab's output instead."
    /// `run.state.readFromOutput`.
    public static let readFromOutput = "Read from the output"
    /// `run.problem.unresolved.missing`: an unresolved row's reason (label and help).
    public static let unresolvedMissing = "This file was not found in the project."

    /// `run.task.run.help`: the task row's named action and the Run button's label.
    public static func runAction(task: String) -> String {
        "Run “\(task)” in a new terminal tab"
    }

    /// `run.state.running`: the summary while the task runs ("check — Running…").
    public static func summaryWhileRunning(task: String) -> String {
        "\(task) — Running…"
    }

    /// `run.state.failed`.
    public static func failed(exit status: Int) -> String {
        "Failed (exit \(status))"
    }

    /// `run.problems.counts`.
    public static func counts(errors: Int, warnings: Int) -> String {
        "Errors: \(errors), warnings: \(warnings)"
    }

    /// `RunText.summary`: "<task> — <state> · <counts>".
    public static func summary(task: String, state: String, counts: String) -> String {
        "\(task) — \(state) · \(counts)"
    }

    /// `run.problem.severity.*`.
    public static let severityError = "Error"
    public static let severityWarning = "Warning"

    /// `RunProblemRowView.accessibilityLabel`: "Error, Main.swift 3:5, message" (an unresolved row adds its reason).
    public static func problemLabel(severity: String, file: String, line: Int, column: Int, message: String) -> String {
        [severity, "\(file) \(line):\(column)", message].joined(separator: ", ")
    }
}

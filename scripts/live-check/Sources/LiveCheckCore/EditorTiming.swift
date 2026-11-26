import Foundation

/// Every duration of the editor-group checks (E F J K S–Z). No editor check waits with a literal.
public enum EditorTiming {
    /// From asking the copy to open a fixture folder until its project window is there.
    public static let projectOpenWait: Duration = .seconds(15)
    /// Until a just opened project window's content (tree rows, the sidebar's chips) shows through Accessibility (LC2
    /// run 2: J and S–Z looked once, right after the window appeared, and found nothing; F found the same chip later).
    public static let projectContentWait: Duration = .seconds(10)
    /// Until a file opened from the tree shows in an editor, image or diff tab.
    public static let fileOpenWait: Duration = .seconds(8)
    /// Until the git status of a fixture repo is shown (branch line, Changes list).
    public static let gitStatusWait: Duration = .seconds(10)
    /// Until a UI change after one input (a menu toggle, a typed text, a dialog) is visible through Accessibility.
    public static let uiWait: Duration = .seconds(5)
    /// Until a saved file's new contents are on disk.
    public static let saveWait: Duration = .seconds(5)
    /// Until a window (Settings, a project window) has closed.
    public static let closeWait: Duration = .seconds(5)
    /// Until a question (close, unsaved changes) may appear after a close; shorter, since usually none comes.
    public static let questionWait: Duration = .seconds(2)
    /// Pause after an input before a screenshot of something that has no Accessibility trace (drawing only).
    public static let drawSettle: Duration = .milliseconds(500)
}

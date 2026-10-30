import Foundation

/// The question shown while a dirty document is about to be left: which file, and why.
struct UnsavedChangesPrompt: Sendable, Equatable, Identifiable {
    enum Reason: Sendable, Equatable {
        /// Another file was selected in the tree or the Changes list.
        case switchFile
        /// The project window is closing.
        case closeWindow
        /// The app is quitting.
        case quit
        /// The file (or a folder containing it) is about to be moved to the Trash.
        case moveToTrash
    }

    let id = UUID()
    let fileName: String
    let reason: Reason

    /// "Do you want to save the changes you made to “name”?"
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "editor.dialog.title",
            defaultValue: "\(fileName)",
            table: "Editor", bundle: bundle, locale: locale
        )
    }
}

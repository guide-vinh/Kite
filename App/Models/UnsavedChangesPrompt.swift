import Foundation

/// The question shown before documents with unsaved changes are closed: which files, and why.
///
/// One file keeps the classic wording ("Do you want to save the changes you made to “name”?"). Several files (closing
/// other tabs, closing the window, quitting) are asked about once, with the files listed in the message and the
/// default button reading Save All.
struct UnsavedChangesPrompt: Sendable, Equatable, Identifiable {
    enum Reason: Sendable, Equatable {
        /// One or more editor tabs are closing (the tab's close, Close Others, Close Tabs to the Right).
        case closeTab
        /// The project window is closing.
        case closeWindow
        /// The app is quitting.
        case quit
        /// The file (or a folder containing it) is about to be moved to the Trash.
        case moveToTrash
        /// Mark resolved is about to stage the file as it is on disk (review C-m5).
        case markResolved
    }

    let id = UUID()
    /// The names of the files with unsaved changes, in tab order; never empty.
    let fileNames: [String]
    let reason: Reason

    /// The first (for one file, the only) file asked about.
    var fileName: String {
        fileNames.first ?? ""
    }

    /// Whether several files are asked about at once (Save All).
    var isMultiple: Bool {
        fileNames.count > 1
    }

    /// "Do you want to save the changes you made to “name”?", or to N files.
    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        guard isMultiple else {
            return String(
                localized: "editor.dialog.title",
                defaultValue: "\(fileName)",
                table: "Editor", bundle: bundle, locale: locale
            )
        }
        return String(
            localized: "editor.dialog.titleMultiple",
            defaultValue: "\(fileNames.count)",
            table: "Editor", bundle: bundle, locale: locale
        )
    }

    /// "Your changes will be lost…" (for the Trash: what Save and Don't Save really do), preceded by the list of
    /// files when there are several.
    func message(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let warning = warningText(bundle: bundle, locale: locale)
        guard isMultiple else {
            return warning
        }
        return (fileNames + ["", warning]).joined(separator: "\n")
    }

    /// Moving to the Trash and Mark resolved keep a dirty tab open with its text after Don't Save, so their text says
    /// so instead of warning that the changes will be lost.
    private func warningText(bundle: Bundle, locale: Locale) -> String {
        let key: String.LocalizationValue = switch reason {
        case .moveToTrash:
            isMultiple ? "editor.dialog.messageTrashMultiple" : "editor.dialog.messageTrash"
        case .markResolved:
            isMultiple ? "editor.dialog.messageMarkResolvedMultiple" : "editor.dialog.messageMarkResolved"
        case .closeTab, .closeWindow, .quit:
            "editor.dialog.message"
        }
        return String(localized: key, table: "Editor", bundle: bundle, locale: locale)
    }

    /// The default button: Save, or Save All for several files.
    func saveTitle(bundle: Bundle = .main, locale: Locale = .current) -> String {
        isMultiple
            ? String(localized: "editor.dialog.saveAll", table: "Editor", bundle: bundle, locale: locale)
            : String(localized: "editor.dialog.save", table: "Editor", bundle: bundle, locale: locale)
    }
}

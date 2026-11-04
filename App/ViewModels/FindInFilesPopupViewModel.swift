import Foundation
import Observation

/// The Find in Files popup of one project window (`WorkspaceViewModel.findPopup`): whether it is shown, the search it
/// edits (`find`, the window's `FindInFilesViewModel`) and the preview of the selected match (`preview`).
///
/// The query, its options and the globs live in `find`, which lives as long as the window, so they are there again
/// when the popup opens again (in memory, per window). Opening it asks the query field for the keyboard
/// (`focusRequest`); closing it (Esc, a click outside, Return on a result) gives the keyboard back to the view that had
/// it before (`restoreFocus`, set by the popup's view).
@MainActor
@Observable
final class FindInFilesPopupViewModel {
    private(set) var isPresented = false
    /// Grows with each opening; the query field takes the keyboard when it changes (also while already shown).
    private(set) var focusRequest = 0

    @ObservationIgnored let find: FindInFilesViewModel
    @ObservationIgnored let preview: FindPreviewViewModel
    /// Gives the keyboard back to the view that had it before the popup took it (set by the popup's view).
    @ObservationIgnored var restoreFocus: (@MainActor () -> Void)?

    init(find: FindInFilesViewModel, preview: FindPreviewViewModel) {
        self.find = find
        self.preview = preview
    }

    /// Shows the popup with its query field focused. A non-blank `query` (Search Everywhere's "Find in Files: …" row)
    /// replaces the field's text; otherwise the last query, options and globs stay.
    func present(query: String? = nil) {
        if let query, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            find.query = query
        }
        isPresented = true
        focusRequest += 1
    }

    /// Esc, a click outside or an opened result: closes the popup and gives the keyboard back (once).
    func dismiss() {
        guard isPresented else {
            return
        }
        isPresented = false
        restoreFocus?()
    }
}

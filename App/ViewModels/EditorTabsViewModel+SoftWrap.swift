import Foundation

/// View > Soft Wrap for the active tab: per tab, remembered with the tabs (`EditorTabRecord.wrapsLines`).
extension EditorTabsViewModel {
    /// Whether the active tab soft-wraps; `false` without an active text document (the item is then disabled).
    var activeTabWrapsLines: Bool {
        canToggleSoftWrap && activeEditor?.wrapsLines == true
    }

    /// Whether View > Soft Wrap applies: the active tab shows a text document (not a diff, a notice or nothing).
    var canToggleSoftWrap: Bool {
        activeEditor?.document != nil
    }

    /// Turns soft wrap of the active tab the other way and remembers the choice.
    func toggleSoftWrapOfActiveTab() {
        guard canToggleSoftWrap, let editor = activeEditor else {
            return
        }
        editor.toggleSoftWrap()
        persist()
    }
}

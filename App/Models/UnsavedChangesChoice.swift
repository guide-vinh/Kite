/// The answer to "Do you want to save the changes…?" (switching files, closing the window, quitting).
enum UnsavedChangesChoice: Sendable, Equatable, CaseIterable {
    case save
    case dontSave
    case cancel
}

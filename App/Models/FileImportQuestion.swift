import Foundation

/// A dropped item whose name is taken in the folder it was dropped on.
struct FileImportQuestion: Equatable, Identifiable, Sendable {
    let id = UUID()
    let name: String
    let folderName: String
    /// Whether more items of the same drop follow, so the answer can be given for all of them.
    let hasMore: Bool

    func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "import.conflict.title \(name) \(folderName)", table: "Workspace", bundle: bundle, locale: locale
        )
    }
}

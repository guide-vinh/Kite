import Foundation

/// The coordinator's introduction while it is shown (HUBINTRO): where, and the hub folder Start opens.
struct CoordinatorIntroRequest: Sendable, Equatable, Identifiable {
    /// Which window shows the sheet.
    enum Window: Sendable, Equatable {
        /// The project window that shows this project.
        case project(URL)
        /// The Welcome window (no project window to show it in).
        case welcome
    }

    let id = UUID()
    let window: Window
    /// The folder Start opens (`CoordinatorLauncher.plannedHubFolder`); `nil`: none can be named (no Documents
    /// folder), so Start reports why.
    var folder: URL?
    /// Whether `folder` was picked with Change… (Start then uses it instead of the stored one).
    var isChosen = false

    /// The folder as the sheet shows it, with `~`.
    var displayPath: String? {
        folder.map { ($0.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath }
    }
}

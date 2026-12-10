import Foundation

/// The window a project quick switcher was asked in: its project, where a failed open is reported (its banner), who
/// opens a project window, and what closes that window's other cards.
@MainActor
struct ProjectSwitcherContext {
    let projectURL: URL
    let errors: WorkspaceErrorReporter?
    let presenter: any ProjectPresenting
    /// Closes the window's Search Everywhere, Quick Open, Go to Line and Find in Files, so only one card is shown.
    var closeOtherCards: @MainActor () -> Void = {}
}

import Foundation

/// Validates a folder as a project and reports failures where the user sees them (`ProjectPickerViewModel`; a fake in
/// tests). The coordinator's launch uses it (`CoordinatorLauncher`, step 52).
@MainActor
protocol ProjectFolderOpening: AnyObject {
    /// The validated project (recorded in the recents), or `nil` after reporting the error to `errors` (the calling
    /// window's banner), else to the Welcome banner.
    func open(_ url: URL, reportingTo errors: WorkspaceErrorReporter?) async -> Project?
    /// Shows `error` in the Welcome banner.
    func report(_ error: ProjectOpenError)
}

extension ProjectPickerViewModel: ProjectFolderOpening {}

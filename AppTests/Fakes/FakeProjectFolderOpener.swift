import Foundation
@testable import Kite

/// `ProjectFolderOpening` that accepts folders (or fails them with `failure`) and records what it opened and reported.
@MainActor
final class FakeProjectFolderOpener: ProjectFolderOpening {
    var failure: ProjectOpenError?
    private(set) var opened: [URL] = []
    private(set) var welcomeErrors: [ProjectOpenError] = []

    func open(_ url: URL, reportingTo errors: WorkspaceErrorReporter?) async -> Project? {
        opened.append(url)
        if let failure {
            if let errors {
                errors.report(failure)
            } else {
                welcomeErrors.append(failure)
            }
            return nil
        }
        return Project(url: url)
    }

    func report(_ error: ProjectOpenError) {
        welcomeErrors.append(error)
    }
}

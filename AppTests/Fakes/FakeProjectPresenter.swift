import Foundation
@testable import Kite

/// Records the projects the rail asked to present.
@MainActor
final class FakeProjectPresenter: ProjectPresenting {
    private(set) var presented: [URL] = []

    func present(_ project: Project) {
        presented.append(project.url)
    }
}

import CoreKit
import Foundation

/// `QuickLookPresenting` for tests and the hosted test app: shows nothing, so no test opens the system panel.
struct InertQuickLookPresenter: QuickLookPresenting {
    @MainActor
    func preview(_: [URL], at _: Int) {}

    @MainActor
    func preview(_: [URL], at _: Int, follower _: QuickLookFollower) {}

    @MainActor
    func isShowing(for _: UUID) -> Bool {
        false
    }

    @MainActor
    func close(for _: UUID) {}
}

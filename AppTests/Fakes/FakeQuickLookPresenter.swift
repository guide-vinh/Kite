import CoreKit
import Foundation

/// `QuickLookPresenting` that records what it was asked to show (G11, TREEQL); the system panel never opens. It
/// "shows" a follower's files until `close(for:)`, `closeByUser()` or another `preview`.
@MainActor
final class FakeQuickLookPresenter: QuickLookPresenting {
    struct Call: Equatable {
        let files: [URL]
        let index: Int
        /// The follower's id; `nil` for a preview handed over without one.
        var followerID: UUID?
    }

    private(set) var calls: [Call] = []
    private(set) var closeCalls = 0
    private var shown: QuickLookFollower?

    nonisolated init() {}

    func preview(_ files: [URL], at index: Int) {
        calls.append(Call(files: files, index: index))
        shown = nil
    }

    func preview(_ files: [URL], at index: Int, follower: QuickLookFollower) {
        calls.append(Call(files: files, index: index, followerID: follower.id))
        shown = follower
    }

    func isShowing(for followerID: UUID) -> Bool {
        shown?.id == followerID
    }

    func close(for followerID: UUID) {
        guard isShowing(for: followerID) else {
            return
        }
        closeCalls += 1
        shown = nil
    }

    /// The panel's close button or Esc: it closes without the follower asking.
    func closeByUser() {
        shown = nil
    }

    /// A key typed while the panel is key, handed to the follower as `QuickLookPanelPresenter` does.
    func type(_ key: QuickLookKey) {
        shown?.onKey(key)
    }
}

import CoreKit
import Foundation

/// `GitSnapshotting` returning scripted results and recording every call. `hold()` makes calls wait until
/// `release()`, as a slow git does.
actor FakeGitSnapshotService: GitSnapshotting {
    /// A valid tree id made of one repeated hex digit ("a" … "f", "0" … "9").
    static func tree(_ digit: Character) -> GitTreeID {
        try! GitTreeID(hex: String(repeating: digit, count: GitTreeID.sha1Length))
    }

    private(set) var snapshotFolders: [URL] = []
    private(set) var changesCalls: [(baseline: GitTreeID, folder: URL)] = []
    private var snapshotResult: Result<GitSnapshot, GitError> = .success(GitSnapshot(tree: tree("a")))
    private var changesResult: Result<GitSessionChanges, GitError> = .success(
        GitSessionChanges(current: GitSnapshot(tree: tree("b")), changes: [])
    )
    private var isHolding = false
    private var held: [CheckedContinuation<Void, Never>] = []

    var changesCallCount: Int {
        changesCalls.count
    }

    func setSnapshot(_ result: Result<GitSnapshot, GitError>) {
        snapshotResult = result
    }

    func setChanges(_ result: Result<GitSessionChanges, GitError>) {
        changesResult = result
    }

    /// Calls from now on wait until `release()`.
    func hold() {
        isHolding = true
    }

    /// Lets every waiting call finish; later calls no longer wait.
    func release() {
        isHolding = false
        let waiting = held
        held = []
        waiting.forEach { $0.resume() }
    }

    /// Whether a call is waiting in `hold()`.
    var isWaiting: Bool {
        !held.isEmpty
    }

    func snapshot(of repository: URL) async throws(GitError) -> GitSnapshot {
        snapshotFolders.append(repository)
        await waitIfHeld()
        return try snapshotResult.get()
    }

    func changes(since baseline: GitTreeID, in repository: URL) async throws(GitError) -> GitSessionChanges {
        changesCalls.append((baseline, repository))
        await waitIfHeld()
        return try changesResult.get()
    }

    private func waitIfHeld() async {
        if isHolding {
            await withCheckedContinuation { held.append($0) }
        }
    }
}

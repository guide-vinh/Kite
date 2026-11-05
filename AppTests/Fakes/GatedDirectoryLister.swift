import CoreKit
import Foundation

/// `DirectoryListing` over an in-memory tree whose calls can be held one by one. While gating is on, every call is
/// announced on `started` (after its gate exists) and waits until the test releases exactly that call, so a test
/// orders concurrent listings without sleeps. Contents are read after the release, so a test can change a folder
/// while its listing is held.
actor GatedDirectoryLister: DirectoryListing {
    struct Call: Equatable {
        let id: Int
        let path: String
        let options: ListingOptions
    }

    /// Gated calls not yet taken by `nextStarted()`, in arrival order.
    private var unclaimed: [Call] = []
    private var claimers: [CheckedContinuation<Call, Never>] = []
    private var contents: [String: [FileNode]] = [:]
    private var isGating = false
    private var gates: [Int: CheckedContinuation<FileSystemError?, Never>] = [:]
    private var nextID = 0

    func setChildren(_ children: [FileNode], of directory: URL) {
        contents[FakeDirectoryLister.path(directory)] = children
    }

    /// The next gated call to start (each call is returned once), waiting until one starts.
    func nextStarted() async -> Call {
        if !unclaimed.isEmpty {
            return unclaimed.removeFirst()
        }
        return await withCheckedContinuation { claimers.append($0) }
    }

    private func announce(_ call: Call) {
        if claimers.isEmpty {
            unclaimed.append(call)
        } else {
            claimers.removeFirst().resume(returning: call)
        }
    }

    /// Calls from now on wait until `release(_:failing:)` names them.
    func startGating() {
        isGating = true
    }

    /// Lets one held call finish: with the folder's contents, or with `error`.
    func release(_ call: Call, failing error: FileSystemError? = nil) {
        gates.removeValue(forKey: call.id)?.resume(returning: error)
    }

    func children(of directory: URL, options: ListingOptions) async throws(FileSystemError) -> [FileNode] {
        let path = FakeDirectoryLister.path(directory)
        if isGating {
            let call = Call(id: nextID, path: path, options: options)
            nextID += 1
            let failure = await withCheckedContinuation { continuation in
                gates[call.id] = continuation
                announce(call)
            }
            if let failure {
                throw failure
            }
        }
        let children = contents[path] ?? []
        return options.includeHidden ? children : children.filter { !$0.isHidden }
    }
}

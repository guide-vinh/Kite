import CoreKit
import Foundation

/// `DirectoryListing` over an in-memory tree. Records a call log of listed URLs and options. `hold()` makes calls
/// (already logged) wait until `release()`, so a test can act while a listing is in flight.
///
/// Directories are matched by path without a trailing slash, so a test can name them either way.
actor FakeDirectoryLister: DirectoryListing {
    struct Call: Equatable {
        let path: String
        let options: ListingOptions
    }

    private(set) var calls: [Call] = []
    private var contents: [String: [FileNode]] = [:]
    private var failures: [String: FileSystemError] = [:]
    private var isHolding = false
    /// The only folder held; `nil`: all.
    private var heldPath: String?
    private var held: [CheckedContinuation<Void, Never>] = []

    func setChildren(_ children: [FileNode], of directory: URL) {
        contents[Self.path(directory)] = children
        failures[Self.path(directory)] = nil
    }

    func setFailure(_ error: FileSystemError, for directory: URL) {
        failures[Self.path(directory)] = error
    }

    /// Paths listed so far, in call order.
    var listedPaths: [String] {
        calls.map(\.path)
    }

    func listCount(of directory: URL) -> Int {
        calls.count(where: { $0.path == Self.path(directory) })
    }

    func clearLog() {
        calls = []
    }

    /// Number of calls waiting for `release()`.
    var heldCount: Int {
        held.count
    }

    /// Calls from now on wait (after being logged) until `release()`.
    /// - Parameter folder: only this folder's calls wait; `nil`: all.
    func hold(only folder: URL? = nil) {
        isHolding = true
        heldPath = folder.map(Self.path)
    }

    /// Lets every waiting call finish; later calls no longer wait.
    func release() {
        isHolding = false
        let waiting = held
        held = []
        for continuation in waiting {
            continuation.resume()
        }
    }

    func children(of directory: URL, options: ListingOptions) async throws(FileSystemError) -> [FileNode] {
        let path = Self.path(directory)
        calls.append(Call(path: path, options: options))
        if isHolding, heldPath == nil || heldPath == path {
            await withCheckedContinuation { held.append($0) }
        }
        if let failure = failures[path] {
            throw failure
        }
        let children = contents[path] ?? []
        return options.includeHidden ? children : children.filter { !$0.isHidden }
    }

    static func path(_ url: URL) -> String {
        var path = url.standardizedFileURL.path(percentEncoded: false)
        while path.count > 1, path.hasSuffix("/") {
            path.removeLast()
        }
        return path
    }
}

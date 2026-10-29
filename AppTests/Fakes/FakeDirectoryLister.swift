import CoreKit
import Foundation

/// `DirectoryListing` over an in-memory tree. Records a call log of listed URLs and options.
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

    func children(of directory: URL, options: ListingOptions) async throws(FileSystemError) -> [FileNode] {
        let path = Self.path(directory)
        calls.append(Call(path: path, options: options))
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

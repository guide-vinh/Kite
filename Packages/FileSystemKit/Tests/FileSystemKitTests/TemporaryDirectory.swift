import Foundation

/// A unique temp directory for one test. Call `remove()` in a `defer`.
struct TemporaryDirectory {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "FileSystemKitTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    func remove() {
        // Best-effort cleanup of a temp dir; a failure here must not mask the test result.
        try? FileManager.default.removeItem(at: url)
    }

    @discardableResult
    func makeFile(_ relativePath: String, contents: String = "") throws -> URL {
        let file = url.appending(path: relativePath, directoryHint: .notDirectory)
        try Data(contents.utf8).write(to: file)
        return file
    }

    @discardableResult
    func makeDirectory(_ relativePath: String) throws -> URL {
        let directory = url.appending(path: relativePath, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    @discardableResult
    func makeSymlink(_ relativePath: String, destination: String) throws -> URL {
        let link = url.appending(path: relativePath, directoryHint: .notDirectory)
        try FileManager.default.createSymbolicLink(
            atPath: link.path(percentEncoded: false),
            withDestinationPath: destination
        )
        return link
    }
}

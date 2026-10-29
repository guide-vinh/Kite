import CoreKit
import Foundation

/// Checks that a URL names an existing directory before it is listed or watched.
enum DirectoryValidator {
    /// Throws `.notFound`, `.notADirectory`, or a mapped error. A symlink to a directory is accepted.
    static func validate(_ url: URL) throws(FileSystemError) {
        let values: URLResourceValues
        do {
            values = try url.resolvingSymlinksInPath().resourceValues(forKeys: [.isDirectoryKey])
        } catch {
            throw FileSystemErrorMapping.map(error, url: url)
        }
        guard values.isDirectory == true else {
            throw .notADirectory(url)
        }
    }
}

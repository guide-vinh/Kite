import CoreKit
import Foundation

/// `FileInfoProviding` backed by `URL` resource values. Disk access runs off the caller's actor (`@concurrent`).
public struct FileManagerFileInfoProvider: FileInfoProviding {
    private static let keys: Set<URLResourceKey> = [
        .fileSizeKey, .contentModificationDateKey, .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey,
    ]

    public init() {}

    @concurrent
    public func info(for url: URL) async throws(FileInfoError) -> FileInfo {
        let values: URLResourceValues
        do {
            values = try url.resourceValues(forKeys: Self.keys)
        } catch {
            throw .unreadable(path: url.path(percentEncoded: false))
        }
        return FileInfo(
            url: url,
            isDirectory: values.isDirectory == true,
            size: Int64(values.fileSize ?? 0),
            modificationDate: values.contentModificationDate,
            isPackage: values.isPackage == true,
            isSymlink: values.isSymbolicLink == true
        )
    }
}

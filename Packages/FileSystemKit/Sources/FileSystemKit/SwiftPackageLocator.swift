import CoreKit
import Foundation

/// Finds `Package.swift` files at the project root and up to `FileSystemLimits.swiftPackageSearchDepth` folder levels
/// below it, and turns each into `swift build` / `swift test` tasks (FR-RUN-01, `SwiftPackageLocatorTests`).
///
/// Never enters hidden folders (`.build`, `.git`, ...), `node_modules` or symlinked folders. Only file names are read,
/// never a manifest's contents, and nothing is run.
public struct SwiftPackageLocator: Sendable {
    /// The manifest's file name.
    public static let manifestName = "Package.swift"
    /// Folder names never entered besides hidden ones.
    public static let skippedFolderNames: Set<String> = ["node_modules"]

    private static let swiftWord = "swift"
    private static let packagePathFlag = "--package-path"
    private static let actions = ["build", "test"]
    private static let resourceKeys: Set<URLResourceKey> = [.isDirectoryKey, .isSymbolicLinkKey]

    private let maxDepth: Int

    public init(maxDepth: Int = FileSystemLimits.swiftPackageSearchDepth) {
        self.maxDepth = maxDepth
    }

    /// The tasks of every package found, sorted by the package's relative path (the root first), how many package
    /// paths were skipped because `ShellWord` refuses them, and how many folders could not be listed.
    public func tasks(in root: URL) -> (tasks: [ProjectTask], skippedNames: Int, unlistedFolders: Int) {
        var found = packagePaths(in: root)
        found.paths.sort()
        var tasks: [ProjectTask] = []
        var skipped = 0
        for path in found.paths {
            guard let packageTasks = Self.tasks(forPackageAt: path) else {
                skipped += 1
                continue
            }
            tasks += packageTasks
        }
        return (tasks, skipped, found.unlisted)
    }

    /// `swift build` and `swift test` for the package at `relativePath` (`""` = root), or `nil` when the path cannot
    /// be typed. Both run from the project root (`folder` is `""`), with `--package-path` below it.
    static func tasks(forPackageAt relativePath: String) -> [ProjectTask]? {
        var suffix: [String] = []
        if !relativePath.isEmpty {
            guard let word = ShellWord.quoted(relativePath) else { return nil }
            suffix = [packagePathFlag, word]
        }
        return actions.map { action in
            let name = relativePath.isEmpty ? action : "\(action) (\(relativePath))"
            let line = ([swiftWord, action] + suffix).joined(separator: " ")
            return ProjectTask(kind: .swiftPackage, name: name, detail: nil, commandLine: line)
        }
    }

    /// Relative paths of the folders that hold a `Package.swift`, breadth first.
    private func packagePaths(in root: URL) -> (paths: [String], unlisted: Int) {
        var paths: [String] = []
        var unlisted = 0
        var level: [(url: URL, path: String)] = [(root, "")]
        for depth in 0 ... maxDepth {
            var next: [(url: URL, path: String)] = []
            for folder in level {
                if Self.isRegularFile(folder.url.appending(path: Self.manifestName, directoryHint: .notDirectory)) {
                    paths.append(folder.path)
                }
                guard depth < maxDepth else { continue }
                guard let children = Self.subfolders(of: folder.url) else {
                    unlisted += 1
                    continue
                }
                next += children.map { ($0.url, folder.path.isEmpty ? $0.name : folder.path + "/" + $0.name) }
            }
            level = next
        }
        return (paths, unlisted)
    }

    /// The folders `url` holds that the search may enter, or `nil` when it cannot be listed.
    private static func subfolders(of url: URL) -> [(url: URL, name: String)]? {
        let entries: [URL]
        do {
            entries = try FileManager.default.contentsOfDirectory(
                at: url, includingPropertiesForKeys: Array(resourceKeys), options: []
            )
        } catch {
            return nil
        }
        return entries.compactMap { entry in
            let name = entry.lastPathComponent
            // An entry whose type cannot be read (gone or unreadable) is not entered; nothing else depends on it.
            guard !name.hasPrefix("."), !skippedFolderNames.contains(name),
                  let values = try? entry.resourceValues(forKeys: resourceKeys),
                  values.isDirectory == true, values.isSymbolicLink != true
            else { return nil }
            return (entry, name)
        }
    }

    private static func isRegularFile(_ url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path(percentEncoded: false), isDirectory: &isDirectory)
            && !isDirectory.boolValue
    }
}

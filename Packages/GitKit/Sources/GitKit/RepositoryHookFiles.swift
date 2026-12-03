import CryptoKit
import Foundation

/// The hooks in a hooks folder: the files git would run. Lists the folder only; reads and runs nothing.
enum RepositoryHookFiles {
    /// `git init` writes these examples; git never runs them.
    static let sampleSuffix = ".sample"
    static let homePrefix = "~/"

    /// The names of the executable files (links followed) in `folder`, sorted; not `*.sample`, not folders. Empty
    /// when the folder does not exist or cannot be listed: git cannot run a hook from it either.
    static func executables(in folder: URL) -> [String] {
        let files = FileManager.default
        // `try?`: a missing or unreadable folder holds no hook git could run.
        let names = (try? files.contentsOfDirectory(atPath: folder.path(percentEncoded: false))) ?? []
        return names.filter { name in
            guard !name.hasSuffix(sampleSuffix) else { return false }
            let path = folder.appending(path: name, directoryHint: .notDirectory).path(percentEncoded: false)
            var isDirectory: ObjCBool = false
            return files.fileExists(atPath: path, isDirectory: &isDirectory) && !isDirectory.boolValue
                && files.isExecutableFile(atPath: path)
        }
        .sorted()
    }

    static let sha256Prefix = "sha256:"
    static let unreadable = "unreadable"

    /// What stands for the hook's content in the trust fingerprint (reads the file, runs nothing): `sha256:<hex>` of
    /// its bytes up to `maxBytes`; a larger file `size:<bytes>:mtime:<seconds>`; `unreadable` when it cannot be read
    /// (git could not run it either, but a later readable version must still change the fingerprint).
    static func digest(of file: URL, maxBytes: Int = GitKitLimits.hookDigestMaxBytes) -> String {
        let path = file.path(percentEncoded: false)
        // `try?`: an unreadable file has no attributes to show; it is reported as `unreadable`.
        guard let attributes = try? FileManager.default.attributesOfItem(atPath: path),
              let size = (attributes[.size] as? NSNumber)?.intValue
        else { return unreadable }
        guard size <= maxBytes else {
            let modified = (attributes[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
            return "size:\(size):mtime:\(modified)"
        }
        // `try?`: as above, a file that cannot be read stands as `unreadable`.
        guard let data = try? Data(contentsOf: URL(filePath: path), options: .uncached) else { return unreadable }
        return sha256Prefix + SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    /// The folder a `core.hooksPath` value names, as git resolves it: `~/` is the home folder, a relative path is
    /// relative to the worktree's top folder (where git runs hooks).
    static func folder(forHooksPath value: String, root: URL, home: URL) -> URL {
        if value.hasPrefix(homePrefix) {
            return home.appending(path: String(value.dropFirst(homePrefix.count)), directoryHint: .isDirectory)
        }
        if value.hasPrefix("/") {
            return URL(filePath: value, directoryHint: .isDirectory)
        }
        return root.appending(path: value, directoryHint: .isDirectory)
    }
}

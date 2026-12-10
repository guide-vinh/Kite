import Foundation

/// The manifest files task detection reads (step 47, FR-RUN-10), as the composition root takes them from the detector
/// (`AppEnvironment+Run`): a file event in a folder that holds one of them may change the task list.
struct RunManifestNames: Sendable, Equatable {
    /// Names read in the project root: the Makefile names, `package.json`, the lockfiles and `Package.swift`.
    let rootNames: Set<String>
    /// The name read in folders below the root (`Package.swift`).
    let nestedName: String
    /// How deep below the root `nestedName` is looked for.
    let maxDepth: Int
    /// Folder names never searched (besides hidden folders).
    let skippedFolderNames: Set<String>
}

import CoreKit
import Foundation

/// A folder of the file tree whose children have been listed (after filtering).
struct LoadedDirectory: Sendable, Equatable {
    let url: URL
    let children: [FileNode]
}

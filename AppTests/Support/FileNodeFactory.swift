import CoreKit
import Foundation

/// Builds `FileNode`s for fake listings.
enum FileNodeFactory {
    static func folder(_ name: String, in parent: URL, trailingSlash: Bool = true) -> FileNode {
        let url = parent.appending(path: name, directoryHint: trailingSlash ? .isDirectory : .notDirectory)
        return FileNode(url: url, name: name, isDirectory: true, isHidden: false, isSymlink: false, isPackage: false)
    }

    static func file(_ name: String, in parent: URL, hidden: Bool = false) -> FileNode {
        let url = parent.appending(path: name, directoryHint: .notDirectory)
        return FileNode(url: url, name: name, isDirectory: false, isHidden: hidden, isSymlink: false, isPackage: false)
    }
}

import CoreKit
import Foundation
import Testing

struct FileNodeTests {
    static func node(
        isDirectory: Bool, isSymlink: Bool = false, isPackage: Bool = false, isLinkToItsOwnFolder: Bool = false
    ) -> FileNode {
        FileNode(
            url: URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "node"),
            name: "node",
            isDirectory: isDirectory,
            isHidden: false,
            isSymlink: isSymlink,
            isPackage: isPackage,
            isLinkToItsOwnFolder: isLinkToItsOwnFolder
        )
    }

    @Test func plainDirectoryIsExpandable() {
        #expect(Self.node(isDirectory: true).isExpandable)
    }

    @Test func fileIsNotExpandable() {
        #expect(!Self.node(isDirectory: false).isExpandable)
    }

    @Test func packageIsNotExpandable() {
        #expect(!Self.node(isDirectory: true, isPackage: true).isExpandable)
    }

    /// FIXBASICS: a link to a folder opens as a folder, unless the folder holds the link (no loop).
    @Test func symlinkToDirectoryIsExpandableUnlessItHoldsTheLink() {
        #expect(Self.node(isDirectory: true, isSymlink: true).isExpandable)
        #expect(!Self.node(isDirectory: true, isSymlink: true, isLinkToItsOwnFolder: true).isExpandable)
    }

    /// FR-TREE-14, FR-TREE-24: file actions act inside a folder only, never inside a link the tree opens.
    @Test func onlyAFolderThatIsNoLinkIsAnActionFolder() {
        #expect(Self.node(isDirectory: true).isActionFolder)
        #expect(!Self.node(isDirectory: true, isSymlink: true).isActionFolder)
        #expect(!Self.node(isDirectory: true, isPackage: true).isActionFolder)
        #expect(!Self.node(isDirectory: false).isActionFolder)
    }

    @Test func idIsURL() {
        let node = Self.node(isDirectory: false)
        #expect(node.id == node.url)
    }
}

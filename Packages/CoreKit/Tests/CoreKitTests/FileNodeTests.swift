import CoreKit
import Foundation
import Testing

struct FileNodeTests {
    static func node(isDirectory: Bool, isSymlink: Bool = false, isPackage: Bool = false) -> FileNode {
        FileNode(
            url: URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "node"),
            name: "node",
            isDirectory: isDirectory,
            isHidden: false,
            isSymlink: isSymlink,
            isPackage: isPackage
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

    @Test func symlinkToDirectoryIsNotExpandable() {
        #expect(!Self.node(isDirectory: true, isSymlink: true).isExpandable)
    }

    @Test func idIsURL() {
        let node = Self.node(isDirectory: false)
        #expect(node.id == node.url)
    }
}

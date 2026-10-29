import AppKit
import Foundation
@testable import Kite
import Testing

/// The real `NSWorkspace` provider (no disk access for type keys; a temporary folder for the path key).
struct WorkspaceFileIconProviderTests {
    @Test(arguments: [FileIconKey.type("swift"), .type(""), .type("no-such-extension-kite"), .folder])
    func returnsAnIconForEveryType(key: FileIconKey) async {
        let image = await WorkspaceFileIconProvider().icon(for: key)
        #expect(image.size.width > 0)
        #expect(!image.representations.isEmpty)
    }

    @Test func returnsTheIconOfAnItemOnDisk() async {
        let folder = FileManager.default.temporaryDirectory.path(percentEncoded: false)
        let image = await WorkspaceFileIconProvider().icon(for: .path(folder))
        #expect(image.size.width > 0)
    }
}

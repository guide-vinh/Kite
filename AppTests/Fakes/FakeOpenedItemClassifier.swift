import Foundation
@testable import Kite

/// `OpenedItemClassifying` over a fixed set of folders; every other URL is a file.
struct FakeOpenedItemClassifier: OpenedItemClassifying {
    var folders: Set<URL> = []

    func classify(_ urls: [URL]) async -> OpenedItems {
        OpenedItems.split(urls) { folders.contains($0) }
    }
}

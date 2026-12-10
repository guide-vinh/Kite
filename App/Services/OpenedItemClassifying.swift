import Foundation

/// Splits URLs from the system into folders and files (`KiteAppDelegate`); `FileManagerOpenedItemClassifier`, a fake
/// in tests.
protocol OpenedItemClassifying: Sendable {
    func classify(_ urls: [URL]) async -> OpenedItems
}

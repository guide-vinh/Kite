import Foundation

/// Opens an item with the app the system associates with it ("Open with Default App").
protocol DefaultAppOpening: Sendable {
    /// Returns `false` when the system could not open the item.
    @MainActor
    func open(_ url: URL) -> Bool
}

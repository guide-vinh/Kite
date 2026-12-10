import Foundation

/// Shows an item selected in a Finder window ("Reveal in Finder").
protocol FileRevealing: Sendable {
    @MainActor
    func reveal(_ url: URL)
}

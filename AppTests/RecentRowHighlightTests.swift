import Foundation
@testable import Kite
import Testing

struct RecentRowHighlightTests {
    private static func item(_ name: String, available: Bool = true) -> RecentProjectItem {
        RecentProjectItem(url: URL(filePath: "/Developer/\(name)", directoryHint: .isDirectory), isAvailable: available)
    }

    private let items = [item("Missing", available: false), item("Kite"), item("Other")]

    @Test func withoutHoverTheFirstAvailableRowIsHighlighted() {
        #expect(RecentRowHighlight.highlightedID(in: items, hovered: nil) == items[1].id)
    }

    @Test func theHoveredAvailableRowWins() {
        #expect(RecentRowHighlight.highlightedID(in: items, hovered: items[2].id) == items[2].id)
    }

    @Test func aHoveredMissingRowIsNotHighlighted() {
        #expect(RecentRowHighlight.highlightedID(in: items, hovered: items[0].id) == items[1].id)
    }

    @Test func noAvailableRowsHighlightNothing() {
        #expect(RecentRowHighlight.highlightedID(in: [Self.item("Gone", available: false)], hovered: nil) == nil)
        #expect(RecentRowHighlight.highlightedID(in: [], hovered: nil) == nil)
    }
}

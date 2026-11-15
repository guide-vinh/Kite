import CoreGraphics
@testable import Kite
import Testing

/// Where a mouse-down goes while a popup card's scrim is in the window (UX1-05, UX1-06).
struct PopupScrimClickRouteTests {
    private static let card = CGRect(x: 100, y: 80, width: 300, height: 200)
    private static let cutout = CGRect(x: 20, y: 60, width: 120, height: 24)
    private static let titleRow: CGFloat = 38
    private static let outside = CGPoint(x: 600, y: 500)

    private func route(
        _ point: CGPoint, _ outsideClick: PopupOutsideClick, isActive: Bool = true
    ) -> PopupScrimClickRoute {
        PopupScrimClickRoute.route(
            at: point, outsideClick: outsideClick, isActive: isActive, card: Self.card, cutout: Self.cutout,
            titleRowHeight: Self.titleRow
        )
    }

    @Test func aDismissedCardsScrimTakesNoClick() {
        #expect(route(Self.outside, .closes, isActive: false) == .ignored)
        #expect(route(Self.outside, .closesAndPassesThrough, isActive: false) == .ignored)
        #expect(route(CGPoint(x: 10, y: 10), .closes, isActive: false) == .ignored)
    }

    @Test func aModalCardOnlyClosesEverywhere() {
        for point in [Self.outside, CGPoint(x: 10, y: 10), CGPoint(x: Self.cutout.midX, y: Self.cutout.midY)] {
            #expect(route(point, .closes) == .closes)
        }
    }

    @Test func anAnchoredCardPassesAClickOutsideThrough() {
        #expect(route(Self.outside, .closesAndPassesThrough) == .closesAndPassesThrough)
        #expect(route(CGPoint(x: 10, y: Self.titleRow + 1), .closesAndPassesThrough) == .closesAndPassesThrough)
    }

    @Test func anAnchoredCardKeepsTheTitleRowAndTheCutoutAndItsOwnClicks() {
        #expect(route(CGPoint(x: 500, y: Self.titleRow - 1), .closesAndPassesThrough) == .closes)
        #expect(route(CGPoint(x: Self.cutout.midX, y: Self.cutout.midY), .closesAndPassesThrough) == .closes)
        #expect(route(CGPoint(x: Self.card.midX, y: Self.card.midY), .closesAndPassesThrough) == .ignored)
    }

    @Test func anAnchoredCardWhoseFrameIsNotKnownYetIsModal() {
        let route = PopupScrimClickRoute.route(
            at: Self.outside, outsideClick: .closesAndPassesThrough, isActive: true, card: nil, cutout: nil,
            titleRowHeight: Self.titleRow
        )
        #expect(route == .closes)
    }
}

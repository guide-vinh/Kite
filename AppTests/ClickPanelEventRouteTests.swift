@testable import Kite
import Testing

/// What an event does to the editor's Info card (UX1-11).
struct ClickPanelEventRouteTests {
    @Test func aClickElsewhereClosesTheCardAndGoesOn() {
        #expect(ClickPanelEventRoute.route(for: .mouseDown, onCard: false, onAnchor: false) == .closesAndPassesOn)
    }

    @Test func aClickOnTheCardOrItsButtonKeepsItForTheButtonsOwnToggle() {
        #expect(ClickPanelEventRoute.route(for: .mouseDown, onCard: true, onAnchor: false) == .keeps)
        #expect(ClickPanelEventRoute.route(for: .mouseDown, onCard: false, onAnchor: true) == .keeps)
    }

    @Test func escapeClosesTheCardAndEndsThere() {
        #expect(ClickPanelEventRoute.route(for: .escape, onCard: false, onAnchor: false) == .closesAndConsumes)
    }

    /// Review A m2: Esc in another window (Settings, another project window) is that window's.
    @Test func escapeInAnotherWindowKeepsTheCardAndGoesOn() {
        #expect(ClickPanelEventRoute.route(for: .escape, onCard: false, onAnchor: false, inWindow: false) == .keeps)
    }

    @Test func otherKeysGoToTheEditor() {
        #expect(ClickPanelEventRoute.route(for: .otherKey, onCard: false, onAnchor: false) == .keeps)
    }
}

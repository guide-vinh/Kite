import AppKit
@testable import Kite
import Testing

/// Review A, M3: the editor's Get Info card (`ClickPanelPresenter`, a child panel of the window) closes when its
/// project is hidden by a switch, and when a card opens over the editor, so the next Esc goes to the card. Before, it
/// floated over the other project, over the card, and took the card's Esc.
@MainActor
@Suite(.serialized)
struct EditorInfoPanelProjectTests {
    private var cards: [NSWindow] {
        NSApp.windows.filter { $0.isVisible && $0.identifier == ClickPanelPresenter.panelIdentifier }
    }

    /// Opens harbor's Info card with one click on its button.
    private func openInfo(in hosted: TwoProjectWindow) async throws {
        let anchor = try #require(hosted.shownView(of: ClickPanelAnchorView.self), "harbor's Info button")
        let frame = anchor.convert(anchor.bounds, to: nil)
        try await hosted.click(at: NSPoint(x: frame.midX, y: frame.midY))
        #expect(await Poll.until(timeout: .seconds(2)) { !cards.isEmpty }, "one click on Info shows the card")
    }

    @Test func theCardClosesWhenItsProjectIsHidden() async throws {
        let hosted = try await TwoProjectWindow.make()
        try await openInfo(in: hosted)
        await hosted.showMeadow()
        #expect(await Poll.until { cards.isEmpty }, "harbor's card does not float over meadow")
        await hosted.showHarbor()
        // Review C m9: wait until the Info button is shown again (where the card would show from), not a fixed time.
        #expect(await Poll.until { hosted.shownView(of: ClickPanelAnchorView.self) != nil }, "harbor's Info button")
        #expect(cards.isEmpty, "it does not come back on its own")
        await hosted.close()
    }

    @Test func theCardClosesWhenACardOpensAndEscGoesToThatCard() async throws {
        let hosted = try await TwoProjectWindow.make()
        try await openInfo(in: hosted)
        hosted.harbor.showGoToLine()
        #expect(await Poll.until { hosted.focusedCardField != nil }, "Go to Line's field has the keyboard")
        #expect(await Poll.until { cards.isEmpty }, "the Info card made way for Go to Line")
        try await hosted.pressEscape()
        #expect(await Poll.until { !hosted.harbor.goToLine.isPresented }, "Esc closed Go to Line")
        await hosted.close()
    }
}

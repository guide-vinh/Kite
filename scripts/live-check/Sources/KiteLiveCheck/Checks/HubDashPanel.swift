import ApplicationServices
import Foundation
import LiveCheckCore

/// HUB.dash: the Coordinator dashboard in the front project window as AX shows it. The panel is shown while its Hide
/// button is there (or, in a narrow window, its strip's button); rows combine their texts into one label.
@MainActor
struct HubDashPanel {
    let workspace: V1Workspace

    var isShown: Bool {
        !buttons(HubDashFixture.hideButton).isEmpty || !buttons(HubDashFixture.stripButton).isEmpty
    }

    /// Buttons whose label or title is `text`.
    func buttons(_ text: String) -> [AXElement] {
        elements(role: kAXButtonRole).filter { $0.label == text || $0.title == text }
    }

    /// Some element's label, title or value is `text` (the terminal's text does not count).
    func hasText(_ text: String) -> Bool {
        elements(role: nil).contains { [$0.label, $0.title, $0.valueText].contains(text) }
    }

    /// A section title `heading`: its element combines the title and the count ("Waiting for you, 1",
    /// `HubDashboardSectionTitle`), so the text is the heading alone or the heading, a comma and more.
    func hasHeading(_ heading: String) -> Bool {
        elements(role: nil).contains { element in
            [element.label, element.title, element.valueText].compactMap(\.self)
                .contains { $0 == heading || $0.hasPrefix(heading + ",") }
        }
    }

    /// Some element outside the terminal names `project` in its label, title or value.
    func mentions(_ project: String) -> Bool {
        elements(role: nil).contains { element in
            [element.label, element.title, element.valueText].compactMap(\.self).contains { $0.contains(project) }
        }
    }

    /// In a narrow window the panel steps aside to a strip: its button shows it over the terminal.
    func showOverStripIfNeeded(_ context: CheckContext) async throws {
        guard buttons(HubDashFixture.hideButton).isEmpty, let strip = buttons(HubDashFixture.stripButton).first else {
            return
        }
        context.log("HUB.dash: narrow window, the dashboard is a strip; showing it over the terminal")
        try context.gate.press(strip)
        _ = try await Waiter.until(timeout: Timing.hubDashWait) { !buttons(HubDashFixture.hideButton).isEmpty }
    }

    private func elements(role: String?) -> [AXElement] {
        guard let window = workspace.frontWindow else { return [] }
        return AXSearch.all(AXQuery(role: role), under: window).filter { $0.role != kAXTextAreaRole }
    }
}

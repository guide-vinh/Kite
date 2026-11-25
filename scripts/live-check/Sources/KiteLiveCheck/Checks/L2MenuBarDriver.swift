import ApplicationServices
import Foundation
import LiveCheckCore

/// The copy's menu bar AI sessions (steps 51, 52) through Accessibility: the status item is the copy's
/// `AXExtrasMenuBar` child (`NSStatusItem`; its VoiceOver label carries the counts), AXPress on it toggles the panel
/// (`AppKitMenuBarStatusItemHost`), the panel is the copy's window with identifier `menuBar.sessions`, and each session
/// row is a button labelled by `MenuBarRowAccessibility`. Keys go to the copy's PID (the panel is its key window);
/// the footer's New AI Session and Open buttons are never pressed.
@MainActor
struct L2MenuBarDriver {
    let context: CheckContext

    static let extrasMenuBarAttribute = "AXExtrasMenuBar"

    var app: AXElement {
        context.app
    }

    /// The copy's status item, or `nil` while it has none.
    var statusItem: AXElement? {
        app.element(Self.extrasMenuBarAttribute)?.children.first
    }

    /// The status item's label (AXDescription, else its title or help).
    var statusLabel: String? {
        guard let item = statusItem else { return nil }
        return [item.label, item.title, item.help].compactMap(\.self).first { !$0.isEmpty }
    }

    func waitForStatus(sessions: Int, needing: Int) async throws -> Bool {
        try await Waiter.until(timeout: Timing.menuBarSessionsWait) {
            L2MenuBarLabels.iconLabelMatches(statusLabel, sessions: sessions, needing: needing)
        }
    }

    /// The panel window while it shows.
    /// By its identifier; else (should AppKit not pass the identifier to AX) the window holding the footer's
    /// "New AI Session" button, which only the panel has.
    var panel: AXElement? {
        let windows = app.windows
        if let byIdentifier = windows.first(where: { $0.identifier == L2MenuBarLabels.panelIdentifier }) {
            return byIdentifier
        }
        let footer = AXQuery(role: kAXButtonRole, label: L2MenuBarLabels.newSession)
        return windows.first { !isProjectOrSettings($0) && AXSearch.first(footer, under: $0) != nil }
    }

    /// The project windows (their terminal header has a "New AI Session" button too) are never the panel.
    private func isProjectOrSettings(_ window: AXElement) -> Bool {
        V1Workspace(context: context).isProjectWindow(window) || window.title?.isEmpty == false
    }

    /// The session rows in the order shown (top to bottom), each with its parsed label.
    func rows() -> [(element: AXElement, row: L2MenuBarRow)] {
        guard let panel else { return [] }
        let buttons = AXSearch.all(AXQuery(role: kAXButtonRole), under: panel).compactMap { element in
            L2MenuBarRow(label: element.label).map { (element: element, row: $0) }
        }
        return buttons
            .sorted { (TerminalAX.frame(of: $0.element)?.minY ?? 0) < (TerminalAX.frame(of: $1.element)?.minY ?? 0) }
    }

    /// Every text of the panel (headers, the empty text), for evidence and the header test.
    func panelTexts() -> [String] {
        panel.map { TerminalAX.texts(under: $0) } ?? []
    }

    /// AXPress on the status item and waits for the panel (AXPress, not a click: the real cursor stays).
    @discardableResult
    func openPanel() async throws -> AXElement {
        if let panel {
            return panel
        }
        guard let item = statusItem else { throw V1CheckError.notFound("the copy's menu bar status item") }
        try context.gate.press(item)
        var found: AXElement?
        _ = try await Waiter.until(timeout: Timing.menuBarPanelWait) {
            found = panel
            return found != nil
        }
        guard let found else { throw V1CheckError.timedOut("the AI sessions panel after AXPress on the status item") }
        return found
    }

    /// Waits until the panel is gone; returns whether it went.
    func waitForPanelClosed() async throws -> Bool {
        try await Waiter.until(timeout: Timing.menuBarPanelWait) { panel == nil }
    }

    /// Escape (posted to the copy) while the panel shows; for cleanup, logs instead of throwing.
    func closePanelIfShown() async {
        guard panel != nil else { return }
        do {
            try await context.gate.send(KeyStroke(.escape))
            _ = try await waitForPanelClosed()
        } catch {
            context.log("cleanup panel: \(error.localizedDescription)")
        }
    }

    /// One key to the panel, then a short gap so the list moves its focus once per key.
    func send(_ key: KeyCode) async throws {
        try await context.gate.send(KeyStroke(key))
        try await Waiter.pause(Timing.menuBarKeyGap)
    }

    /// The focused element's label (evidence only: SwiftUI's focus in a non-activating panel may not reach AX).
    var focusedLabel: String {
        app.focusedElement.flatMap { $0.label ?? $0.title } ?? "none"
    }
}

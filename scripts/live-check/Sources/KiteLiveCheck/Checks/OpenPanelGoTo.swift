import ApplicationServices
import Foundation
import LiveCheckCore

/// The open panel's Go to field (L, L2.sfo.panel): ⇧⌘G posted to the copy, then the field. The field is taken when it
/// is the app's focused element or focused inside the panel or another window of the copy (the Go to sheet is a child
/// of the panel).
///
/// ROWL: the panel is a shell window of the copy whose file browser is a remote view (`OpenPanelFocus`); its "Open"
/// button shows before the browser takes keys, so ⇧⌘G sent right then was lost. `OpenPanelGoToPolicy` decides when
/// to send: once the panel is the focused window with the focus in its browser, and again when no field shows.
/// The failure names what was focused, how many text fields the panel held and the copy's Find Previous item (it
/// has the same key), never the panel's file names.
@MainActor
struct OpenPanelGoTo {
    let context: CheckContext
    /// What the failure message calls the field.
    let name: String

    static let fieldRoles: Set<String> = [kAXTextFieldRole, kAXComboBoxRole]
    static let goToKey = KeyStroke(.g, [.command, .shift])

    func field(in panel: AXElement) async throws -> AXElement {
        let policy = OpenPanelGoToPolicy()
        let clock = ContinuousClock()
        let start = clock.now
        var lastSend: ContinuousClock.Instant?
        var sends = 0
        while true {
            if lastSend != nil, let field = find(in: panel) {
                return field
            }
            let focus = focus(of: panel)
            switch policy.decide(
                focus: focus,
                sends: sends,
                sinceStart: clock.now - start,
                sinceLastSend: lastSend.map { clock.now - $0 }
            ) {
            case .wait:
                try await Waiter.pause(Timing.pollInterval)
            case let .send(ready):
                sends += 1
                context.log("⇧⌘G \(sends) of \(policy.maxSends)\(ready ? "" : " (panel not taking keys yet)"): "
                    + focus.summary)
                try await context.gate.send(Self.goToKey)
                lastSend = clock.now
            case let .giveUp(reason):
                throw V1CheckError.notFound("\(name) (focused); \(reason); \(readout(panel))")
            }
        }
    }

    /// Whether the panel is the copy's focused window and where the copy's keyboard focus is.
    private func focus(of panel: AXElement) -> OpenPanelFocus {
        let focusedWindow = context.app.element(kAXFocusedWindowAttribute)
        let focused = context.app.focusedElement
        let focusWindow = focused?.element(kAXWindowAttribute)
        return OpenPanelFocus(
            panelIsFocusedWindow: focusedWindow.map { CFEqual($0.raw, panel.raw) } ?? false,
            focusedRole: focused?.role,
            focusIsInPanel: focusWindow.map { CFEqual($0.raw, panel.raw) } ?? false
        )
    }

    private func find(in panel: AXElement) -> AXElement? {
        if let focused = context.app.focusedElement, isField(focused) {
            return focused
        }
        for root in [panel] + context.app.windows {
            if let hit = fields(under: root).first(where: { $0.bool(kAXFocusedAttribute) == true }) {
                return hit
            }
        }
        return nil
    }

    private func isField(_ element: AXElement) -> Bool {
        Self.fieldRoles.contains(element.role ?? "")
    }

    private func fields(under root: AXElement) -> [AXElement] {
        AXSearch.all(AXQuery(), under: root).filter(isField)
    }

    private func readout(_ panel: AXElement) -> String {
        let focused = context.app.focusedElement.map { element in
            [element.role, element.subrole, element.label].compactMap(\.self).joined(separator: " ")
        } ?? "nothing"
        let sheets = panel.children.filter { $0.role == kAXSheetRole }.count
        let findPrevious = AXSearch.menuItem(path: TerminalLabels.findPreviousPath, in: context.app)
            .map { $0.isEnabled == true ? "enabled" : "disabled" } ?? "not found"
        return "focused: \(focused); \(focus(of: panel).summary); text fields in the panel: "
            + "\(fields(under: panel).count); sheets: \(sheets); Edit > Find Previous: \(findPrevious)"
    }
}

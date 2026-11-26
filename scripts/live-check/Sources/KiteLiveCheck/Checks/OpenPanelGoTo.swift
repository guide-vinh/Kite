import ApplicationServices
import Foundation
import LiveCheckCore

/// The open panel's Go to field (L, L2.open.panel): ⇧⌘G posted to the copy, then the field. LC2 run 2 found no field
/// as the app's focused element; the field is now also taken when it is focused inside the panel or another window of
/// the copy (the Go to sheet is a child of the panel). Kite is not sandboxed, so the panel runs in the copy's process.
/// The failure names what was focused and how many text fields the panel held, never the panel's file names.
@MainActor
struct OpenPanelGoTo {
    let context: CheckContext
    /// What the failure message calls the field.
    let name: String

    static let fieldRoles: Set<String> = [kAXTextFieldRole, kAXComboBoxRole]

    func field(in panel: AXElement) async throws -> AXElement {
        try await context.gate.send(KeyStroke(.g, [.command, .shift]))
        var field: AXElement?
        _ = try await Waiter.until(timeout: Timing.terminalUIWait) {
            field = find(in: panel)
            return field != nil
        }
        guard let field else { throw V1CheckError.notFound("\(name) (focused); \(readout(panel))") }
        return field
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
        return "focused: \(focused); text fields in the panel: \(fields(under: panel).count); sheets: \(sheets)"
    }
}

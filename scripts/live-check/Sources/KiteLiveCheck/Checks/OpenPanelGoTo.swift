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
                let service = OpenPanelServiceLocator.servicePID(forCopy: context.pid)
                let target = OpenPanelKeyTarget.goTo(send: sends, serviceFound: service != nil)
                context.log("⇧⌘G \(sends) of \(policy.maxSends) to \(describe(target, service))"
                    + "\(ready ? "" : " (panel not taking keys yet)"): \(focus.summary)")
                if target == .panelService, let service {
                    try await context.gate.sendToPanelService(Self.goToKey, servicePID: service)
                } else {
                    try await context.gate.send(Self.goToKey)
                }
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

    /// The focused Go to field: in the copy (its focused element, the panel, its windows), then in the copy's
    /// open-panel service instance, which hosts the browser and its sheet.
    private func find(in panel: AXElement) -> AXElement? {
        var apps = [context.app]
        if let service = OpenPanelServiceLocator.servicePID(forCopy: context.pid) {
            apps.append(.application(pid: service))
        }
        for app in apps {
            if let focused = app.focusedElement, isField(focused) {
                return focused
            }
            let roots = app.pid == context.pid ? [panel] + app.windows : app.windows
            for root in roots {
                if let hit = fields(under: root).first(where: { $0.bool(kAXFocusedAttribute) == true }) {
                    return hit
                }
            }
        }
        return nil
    }

    /// Posts the Go to sheet's Return where the sheet takes keys: the copy's panel service when it is running
    /// (`OpenPanelKeyTarget.returnKey`; HARNESS2 saw the sheet there, filled, while a Return to the copy was lost),
    /// else the copy. Logged.
    func pressReturn(in field: AXElement) async throws {
        let stroke = KeyStroke(.returnKey)
        let service = OpenPanelServiceLocator.servicePID(forCopy: context.pid)
        let target = OpenPanelKeyTarget.returnKey(serviceFound: service != nil)
        context.log("Return in the Go to field (field pid \(field.pid.map(String.init) ?? "?")) to "
            + describe(target, service))
        if target == .panelService, let service {
            try await context.gate.sendToPanelService(stroke, servicePID: service)
        } else {
            try await context.gate.send(stroke)
        }
    }

    private func describe(_ target: OpenPanelKeyTarget, _ service: pid_t?) -> String {
        switch target {
        case .copy: "the copy" + (service.map { " (panel service pid \($0) found)" } ?? " (no panel service found)")
        case .panelService: "the copy's panel service pid \(service.map(String.init) ?? "?")"
        }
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
        let service = OpenPanelServiceLocator.servicePID(forCopy: context.pid)
        let serviceReadout = service.map { pid in
            let app = AXElement.application(pid: pid)
            let focus = app.focusedElement.map { [$0.role, $0.subrole].compactMap(\.self).joined(separator: " ") }
            return "panel service pid \(pid): \(app.windows.count) AX window(s), focused \(focus ?? "nothing"), "
                + "text fields \(app.windows.map { fields(under: $0).count }.reduce(0, +))"
        } ?? "no panel service of the copy found"
        return "focused: \(focused); \(focus(of: panel).summary); text fields in the panel: "
            + "\(fields(under: panel).count); sheets: \(sheets); Edit > Find Previous: \(findPrevious); "
            + serviceReadout
    }
}

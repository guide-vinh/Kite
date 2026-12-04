import ApplicationServices
import Foundation
import LiveCheckCore

/// LF.chatsend: the Chat of the front project window as AX shows it: the tab's Chat control, the composer (a text area
/// labelled `ChatSendFixture.composerLabel`), buttons by label or title, and texts outside the text areas (the
/// terminal's and the composer's own text do not count).
@MainActor
struct ChatSendScreen {
    let workspace: V1Workspace

    var toggle: AXElement? {
        window.flatMap { AXSearch.first(AXQuery(role: kAXButtonRole, label: LiveFreeLabels.chatToggle), under: $0) }
    }

    var composer: AXElement? {
        window.flatMap {
            AXSearch.first(AXQuery(role: kAXTextAreaRole, label: ChatSendFixture.composerLabel), under: $0)
        }
    }

    /// The copy's keyboard focus is in the composer.
    var composerIsFocused: Bool {
        guard let composer, let focused = workspace.app.focusedElement else { return false }
        return CFEqual(focused.raw, composer.raw)
    }

    var focusReadout: String {
        guard let focused = workspace.app.focusedElement else { return "no focused element" }
        return "focus: \(focused.role ?? "?") \"\(focused.label ?? "")\""
    }

    func button(_ text: String) -> AXElement? {
        elements(role: kAXButtonRole).first { $0.label == text || $0.title == text }
    }

    /// Some element outside the text areas holds `text` in its label, title or value.
    func mentions(_ text: String) -> Bool {
        elements(role: nil).contains { element in
            [element.label, element.title, element.valueText].compactMap(\.self).contains { $0.contains(text) }
        }
    }

    /// What was looked for, for the verdict.
    var readout: String {
        let parts = [
            composer == nil ? "no composer" : "composer shown",
            mentions(ChatSendFixture.earlierPrompt) ? "earlier prompt shown" : "no earlier prompt",
            mentions(ChatSendFixture.secondLine) ? "sent prompt shown" : "no sent prompt",
            mentions(ChatSendFixture.sending) ? "\"Sending…\" shown" : "no \"Sending…\"",
        ]
        return parts.joined(separator: ", ")
    }

    /// The texts outside the text areas (labels, titles, values), for the log when something was not found.
    var texts: [String] {
        elements(role: nil).flatMap { [$0.label, $0.title, $0.valueText].compactMap(\.self) }
            .filter { !$0.isEmpty }
    }

    private var window: AXElement? {
        workspace.frontWindow
    }

    private func elements(role: String?) -> [AXElement] {
        guard let window else { return [] }
        return AXSearch.all(AXQuery(role: role), under: window).filter { $0.role != kAXTextAreaRole }
    }
}

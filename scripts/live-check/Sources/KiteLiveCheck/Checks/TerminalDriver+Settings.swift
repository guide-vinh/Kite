import ApplicationServices
import Foundation
import LiveCheckCore

/// The copy's Settings window (the SwiftUI Settings scene, opened by the app menu's "Settings…"): its tab chips
/// (buttons labelled General, Editor, Appearance, Terminal, Keymap), text fields set by `AXValue` (typed keys only if
/// the value does not reach the app's setting), switches (`Toggle` = checkbox, value 0/1) and segmented pickers
/// (radio buttons titled by their option).
extension TerminalDriver {
    /// Opens Settings (or brings it forward) and returns its window: the one with the General and Keymap chips.
    func openSettings() async throws -> AXElement {
        try context.gate.pressMenuItem([context.identity.bundleName, TerminalLabels.settingsItem])
        var found: AXElement?
        _ = try await Waiter.until(timeout: Timing.terminalUIWait) {
            found = settingsWindow()
            return found != nil
        }
        guard let found else { throw V1CheckError.notFound("the Settings window (General and Keymap chips)") }
        return found
    }

    func settingsWindow() -> AXElement? {
        app.windows.first { window in
            TerminalAX.button(TerminalLabels.generalTab, under: window) != nil
                && TerminalAX.button(TerminalLabels.keymapTab, under: window) != nil
        }
    }

    /// Selects a Settings tab by its chip and waits until `ready` finds the tab's control.
    func showTab(_ label: String, in window: AXElement, ready: AXQuery) async throws -> AXElement {
        try await showTab(label, in: window, what: ready.description) { AXSearch.first(ready, under: window) }
    }

    /// Selects a Settings tab by its chip and waits until `find` returns the tab's control (`what` names it).
    func showTab(
        _ label: String,
        in window: AXElement,
        what: String,
        find: () -> AXElement?
    ) async throws -> AXElement {
        guard let chip = TerminalAX.button(label, under: window) else {
            throw V1CheckError.notFound("the Settings tab chip \"\(label)\"")
        }
        try context.gate.press(chip)
        var control: AXElement?
        _ = try await Waiter.until(timeout: Timing.terminalUIWait) {
            control = find()
            return control != nil
        }
        guard let control else { throw V1CheckError.notFound("\(what) on the Settings tab \(label)") }
        return control
    }

    /// Selects a Settings tab and waits for the segmented option `option` (`SettingsSegments.option`).
    func showTab(_ label: String, in window: AXElement, option: String) async throws -> AXElement {
        try await showTab(label, in: window, what: "the option \"\(option)\"") {
            SettingsSegments.option(option, under: window)
        }
    }

    /// Closes the Settings window by its close button.
    func closeSettings() async throws {
        guard let window = settingsWindow() else { return }
        guard let close = TerminalAX.closeButton(of: window) else {
            throw V1CheckError.notFound("the Settings window's close button")
        }
        try context.gate.press(close)
        _ = try await Waiter.until(timeout: Timing.terminalUIWait) { settingsWindow() == nil }
    }

    /// Puts `text` into a text field: focus, `AXValue`, then a check that the app's setting `key` took it (an AX value
    /// set does not always reach a SwiftUI binding); if not, ⌘A and the text typed as key events. Never the pasteboard.
    /// Returns how the text went in.
    func enter(_ text: String, into field: AXElement, settingKey key: String) async throws -> String {
        try await enter(text, into: field, what: "setting \(key) = \"\(text)\"") { try await stored(text, key) }
    }

    /// Puts `text` into a field (focus, `AXValue`; ⌘A and typed keys when `took` stays false) and returns how.
    func enter(
        _ text: String,
        into field: AXElement,
        what: String,
        took: () async throws -> Bool
    ) async throws -> String {
        try? context.gate.setAttribute(kAXFocusedAttribute, to: kCFBooleanTrue, on: field)
        // try?: focusing first is only a help; the value set below is what matters, and its result is checked.
        try context.gate.setValue(text, on: field)
        if try await took() {
            return "AXValue"
        }
        context.log("the field's AXValue did not take (\(what)); typing it instead")
        try await context.gate.send(KeyStroke(.a, [.command]))
        if text.isEmpty {
            try await context.gate.send(KeyStroke(.delete))
        } else {
            try await context.gate.type(text)
        }
        guard try await took() else { throw V1CheckError.timedOut("\(what) after AXValue and typing") }
        return "typed keys"
    }

    /// The setting `key` holds `text` (empty text: no value or an empty string).
    private func stored(_ text: String, _ key: String) async throws -> Bool {
        let prefs = try await waitForPrefs { prefs in
            text.isEmpty ? (prefs.string(key) ?? "").isEmpty : prefs.string(key) == text
        }
        return text.isEmpty ? (prefs.string(key) ?? "").isEmpty : prefs.string(key) == text
    }

    /// A switch's state (`AXValue` 1 = on), or `nil` when not found.
    func switchIsOn(_ label: String, in window: AXElement) -> Bool? {
        AXSearch.first(AXQuery(role: kAXCheckBoxRole, label: label), under: window)
            .flatMap(\.valueText).map { $0 == "1" }
    }

    /// Sets a switch to `on` by pressing it when it differs, and waits for its value.
    func setSwitch(_ label: String, on: Bool, in window: AXElement) async throws {
        guard let toggle = AXSearch.first(AXQuery(role: kAXCheckBoxRole, label: label), under: window) else {
            throw V1CheckError.notFound("the switch \"\(label)\"")
        }
        if switchIsOn(label, in: window) == on {
            return
        }
        try context.gate.press(toggle)
        guard try await Waiter.until(timeout: Timing.terminalUIWait, { switchIsOn(label, in: window) == on }) else {
            throw V1CheckError.timedOut("the switch \"\(label)\" \(on ? "on" : "off")")
        }
    }

    /// Chooses a segmented picker's option by its radio button (AXPress) and waits until it is selected.
    func choose(_ option: String, in window: AXElement) async throws {
        guard let button = SettingsSegments.option(option, under: window) else {
            throw V1CheckError.notFound("the option \"\(option)\"")
        }
        try context.gate.press(button)
        guard try await Waiter.until(timeout: Timing.terminalUIWait, { SettingsSegments.isSelected(button) }) else {
            throw V1CheckError.timedOut("the option \"\(option)\" selected")
        }
    }
}

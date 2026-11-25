import ApplicationServices
import Foundation
import LiveCheckCore

/// The copy's Settings window as a person uses it: opened from the app menu, a tab chip pressed, a switch turned or a
/// segment chosen, closed by its close button. Switches are system toggles in Accessibility (`AXCheckBox`, value
/// 0/1, labelled with the row title); the text size is a segmented picker (radio buttons, `SettingsSegments`).
@MainActor
struct EditorSettings {
    let driver: EditorDriver
    /// A segmented picker is a radio group in Accessibility; the others are tried after it, in this order, in case
    /// AppKit reports it so (a group only if it holds the radio buttons).
    static let segmentedRoles = [kAXRadioGroupRole, "AXSegmentedControl", kAXGroupRole]

    private var app: AXElement {
        driver.app
    }

    /// The Settings window: the one with the Keymap tab chip.
    func window() -> AXElement? {
        app.windows.first { window in
            EditorAX.first(under: window) { element in
                element.role != kAXStaticTextRole && EditorAX.names(element).contains(EditorLabels.settingsTabKeymap)
            } != nil
        }
    }

    func requireWindow() throws -> AXElement {
        guard let window = window() else { throw EditorCheckError.notFound("Settings window") }
        return window
    }

    /// Opens Settings (app menu > Settings…) on `tab`.
    func open(tab: String) async throws {
        if window() == nil {
            guard let appMenu = EditorAX.appMenuTitle(app) else { throw EditorCheckError.notFound("app menu") }
            try driver.gate.pressMenuItem([appMenu, EditorLabels.settingsItem])
            guard try await Waiter.until(timeout: EditorTiming.uiWait, { window() != nil }) else {
                throw EditorCheckError.timedOut("Settings window")
            }
        }
        let chip = try EditorAX.first(under: requireWindow()) { element in
            ![kAXStaticTextRole, kAXWindowRole].contains(element.role ?? "") && EditorAX.names(element).contains(tab)
        }
        guard let chip else { throw EditorCheckError.notFound("Settings tab \(tab)") }
        try driver.gate.press(chip)
        try await Waiter.pause(Timing.settleAfterInput)
    }

    func control(_ label: String, roles: Set<String>) throws -> AXElement {
        guard let element = try EditorAX.named(label, roles: roles, under: requireWindow()) else {
            throw EditorCheckError.notFound("Settings control \(label)")
        }
        return element
    }

    /// The segmented picker `label`: the first role of `segmentedRoles` that has an element named so with radio
    /// buttons under it, else the element holding all of the picker's options (`EditorLabels.segmentOptions`;
    /// `SettingsSegments`: the stand-in picker does not always carry its label).
    func segmented(_ label: String) throws -> AXElement {
        let window = try requireWindow()
        for role in Self.segmentedRoles {
            if let group = EditorAX.named(label, roles: [role], under: window),
               !SettingsSegments.options(in: group).isEmpty
            {
                return group
            }
        }
        if let options = EditorLabels.segmentOptions[label],
           let group = SettingsSegments.group(holding: options, under: window)
        {
            return group
        }
        throw EditorCheckError.notFound("Settings picker \(label)")
    }

    /// Whether the switch `label` is on.
    func isOn(_ label: String) throws -> Bool {
        try control(label, roles: [kAXCheckBoxRole]).valueText == "1"
    }

    /// Turns the switch `label` on or off (pressing it only when it differs); returns its previous state.
    @discardableResult
    func set(_ label: String, on wanted: Bool) async throws -> Bool {
        let before = try isOn(label)
        if before != wanted {
            try driver.gate.press(control(label, roles: [kAXCheckBoxRole]))
            guard try await Waiter.until(timeout: EditorTiming.uiWait, { try isOn(label) == wanted }) else {
                throw EditorCheckError.timedOut("switch \(label) turning \(wanted ? "on" : "off")")
            }
        }
        driver.context.log("setting \(label): \(before) → \(wanted)")
        return before
    }

    /// The selected segment of the picker `label` (its radio button's title).
    func segment(_ label: String) throws -> String? {
        let group = try segmented(label)
        let selected = SettingsSegments.options(in: group).first(where: SettingsSegments.isSelected)
        return selected.flatMap(SettingsSegments.name)
    }

    /// Chooses the segment `option` of the picker `label`; returns the one selected before.
    @discardableResult
    func choose(_ option: String, in label: String) async throws -> String? {
        let before = try segment(label)
        let group = try segmented(label)
        guard let button = SettingsSegments.options(in: group).first(where: { SettingsSegments.name($0) == option })
        else {
            throw EditorCheckError.notFound("segment \(option) of \(label)")
        }
        try driver.gate.press(button)
        guard try await Waiter.until(timeout: EditorTiming.uiWait, { try segment(label) == option }) else {
            throw EditorCheckError.timedOut("segment \(option) of \(label)")
        }
        driver.context.log("setting \(label): \(before ?? "?") → \(option)")
        return before
    }

    /// Closes the Settings window by its close button.
    func close() async throws {
        guard let settingsWindow = window() else { return }
        guard let button = settingsWindow.element(kAXCloseButtonAttribute) else {
            throw EditorCheckError.notFound("close button of Settings")
        }
        try driver.gate.press(button)
        guard try await Waiter.until(timeout: EditorTiming.closeWait, { window() == nil }) else {
            throw EditorCheckError.timedOut("closing Settings")
        }
    }
}

import ApplicationServices
import Foundation
import LiveCheckCore

/// The ways V1.switch8 switches projects. `perform` returns the instant read just before the decisive event was
/// posted (the AXPress of the tile, the Return in the switcher, the ⌥⌘N key).
enum V1SwitchMethod: String, CaseIterable {
    /// AXPress on the target's rail tile (what a click does; no real mouse).
    case rail = "rail click"
    /// Window > Switch Project… (AXPress on the menu item), type the name, Return.
    case switcher = "switcher (menu)"
    /// ⌃⌘P (the switcher's shortcut), type the name, Return.
    case switcherShortcut = "switcher shortcut ⌃⌘P"
    /// ⌥⌘1…⌥⌘8 (Window > Project N).
    case projectShortcut = "project shortcut ⌥⌘N"

    private static let digits: [KeyCode] = [.one, .two, .three, .four, .five, .six, .seven, .eight]

    @MainActor
    func perform(to target: String, index: Int, in workspace: V1Workspace) async throws -> ContinuousClock.Instant {
        let gate = workspace.context.gate
        switch self {
        case .rail:
            guard let window = workspace.frontWindow, let tile = workspace.tile(target, in: window) else {
                throw V1CheckError.notFound("rail tile \(target)")
            }
            let start = ContinuousClock.now
            try gate.press(tile)
            return start
        case .switcher:
            try gate.pressMenuItem(V1Labels.switchProjectMenu)
            return try await confirm(target, in: workspace)
        case .switcherShortcut:
            try await gate.send(KeyStroke(.p, [.control, .command]))
            return try await confirm(target, in: workspace)
        case .projectShortcut:
            guard Self.digits.indices.contains(index) else { throw V1CheckError.notFound("⌥⌘\(index + 1)") }
            let start = ContinuousClock.now
            try await gate.send(KeyStroke(Self.digits[index], [.option, .command]))
            return start
        }
    }

    /// The switcher's field has the keyboard focus: type the name, let the list filter, then Return.
    @MainActor
    private func confirm(_ target: String, in workspace: V1Workspace) async throws -> ContinuousClock.Instant {
        let focused = try await Waiter.until {
            guard let element = workspace.app.focusedElement else { return false }
            return element.label == V1Labels.switcherField || element.role == kAXTextFieldRole
        }
        guard focused else { throw V1CheckError.notFound("the focused \"\(V1Labels.switcherField)\" field") }
        try await workspace.context.gate.type(target)
        try await Waiter.pause(Timing.settleAfterInput)
        let start = ContinuousClock.now
        try await workspace.context.gate.send(KeyStroke(.returnKey))
        return start
    }
}

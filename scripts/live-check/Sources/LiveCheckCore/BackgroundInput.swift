import Foundation

/// LIVEFREE, `--mode background`: which of `InputGate`'s steps run while the person uses the Mac, and the "needs
/// idle" reason of the others. Accessibility actions and value changes on the copy's own elements reach it without
/// the window server's event stream and without activating it, except AXRaise, which would put the copy's window
/// over the person's. Keys and typing go through the copy's command channel (`CopyHook`). Pointer events (clicks,
/// drags, scrolls, hover) and keys to another process (the open panel's service) have no such route.
public enum BackgroundInput {
    public static let needsIdlePrefix = "needs idle"

    public enum Step: Sendable, Equatable {
        case accessibilityAction(String)
        case accessibilityValue(String)
        case key
        case text
        case pointer(String)
        case panelServiceKey
        /// IDLEWIN: a key that must arrive as a real event (a ⌘ menu key, ⇧⇧'s modifier taps), never the hook.
        case realKey(String)
        /// IDLEWIN: AXShowMenu on a row pops the context menu over the person's screen.
        case contextMenu
        /// IDLEWIN: what the check observes depends on the copy being the active app (a bell's mark, I and M).
        case activeCopy(String)
    }

    /// `nil`: the step runs in background mode; otherwise why it needs the person idle (the copy frontmost).
    public static func needsIdleReason(_ step: Step) -> String? {
        switch step {
        case let .accessibilityAction(name):
            name == raiseAction ? "\(needsIdlePrefix): \(name) would put the copy's window over the person's" : nil
        case .accessibilityValue, .key, .text:
            nil
        case let .pointer(kind):
            "\(needsIdlePrefix): a \(kind) is a pointer event, which only a frontmost copy receives"
        case .panelServiceKey:
            "\(needsIdlePrefix): keys to the open panel's service process have no background route"
        case let .realKey(what):
            "\(needsIdlePrefix): \(what) must arrive as a real key event, which only a frontmost copy receives"
        case .contextMenu:
            "\(needsIdlePrefix): a context menu would pop up over the person's screen"
        case let .activeCopy(what):
            "\(needsIdlePrefix): \(what) depends on the copy being the active app"
        }
    }

    /// A menu item that is disabled while the copy is not the active app: SwiftUI's items read the key window's
    /// focused values, and an inactive app has no key window.
    public static func disabledMenuItemReason(_ path: [String]) -> String {
        "\(needsIdlePrefix): menu item \(path.joined(separator: " > ")) is disabled while the copy is not active"
    }

    /// `kAXRaiseAction` (ApplicationServices' constant, spelled out: this module is Foundation only).
    public static let raiseAction = "AXRaise"
}

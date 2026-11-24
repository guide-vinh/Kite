@testable import TerminalKit

/// A Settings stand-in for the views' `inputBehavior` source: a test changes `value` after the view captured `read`,
/// as a Settings switch does for an open tab (a captured `var` cannot be mutated after a sendable capture).
@MainActor
final class InputBehaviorSwitch {
    var value: TerminalInputBehavior

    init(_ value: TerminalInputBehavior = TerminalInputBehavior()) {
        self.value = value
    }

    /// The source to hand a view or provider; reads `value` at each call.
    var read: @MainActor () -> TerminalInputBehavior {
        { [self] in value }
    }
}

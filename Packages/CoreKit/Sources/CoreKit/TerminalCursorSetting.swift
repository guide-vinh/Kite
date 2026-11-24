/// The user's cursor: its shape and whether it blinks. The terminal draws it in every tab of both engines; a program's
/// DECSCUSR overrides it until the program resets the style, and Reduce Motion always stops the blink.
public struct TerminalCursorSetting: Sendable, Equatable {
    /// Block, blinking: the cursor before the user changes anything (Settings' defaults are built from it).
    public static let `default` = TerminalCursorSetting(shape: .block, blinks: true)

    public var shape: TerminalCursorShape
    public var blinks: Bool

    public init(shape: TerminalCursorShape, blinks: Bool) {
        self.shape = shape
        self.blinks = blinks
    }
}

/// One input event of an OpenKey-style typing run, model-neutral (transcribed from step 10's `OpenKeyStep`).
public enum IMEStep: Equatable, Sendable {
    /// A key the user pressed that reaches the app unchanged, with its real virtual key code.
    case physical(String, keyCode: UInt16)
    /// OpenKey's synthetic Unicode-string event (virtual key 0).
    case synthetic(String)
    /// OpenKey's synthetic Backspaces (virtual key 51), `count` of them.
    case backspace(Int)
}

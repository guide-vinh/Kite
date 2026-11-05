/// The own renderer's cursor style (TE-REN-09): a shape, blinking or steady. A view property until DECSCUSR (T7)
/// and the Settings default (T10) arrive.
struct RendererCursorStyle: Sendable, Equatable {
    var shape: RendererCursorShape
    var isBlinking: Bool

    /// A steady block.
    static let steadyBlock = RendererCursorStyle(shape: .block, isBlinking: false)
    /// A blinking block, the view's default [design choice: the xterm power-on cursor].
    static let blinkingBlock = RendererCursorStyle(shape: .block, isBlinking: true)
}

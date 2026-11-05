/// The shape of the own renderer's cursor (TE-REN-09). Renderer-local: DECSCUSR (T7) and Settings (T10) map onto it.
enum RendererCursorShape: Sendable, Equatable, CaseIterable {
    case block
    case underline
    case bar
}

import Foundation

/// A colour as a program wrote it with SGR (ADR 0031 D5, TE-SEQ-22). The screen stores it unchanged; a renderer
/// turns it into RGB with `TerminalPalette` at draw time, so a theme change recolours everything already on screen.
public enum TerminalColor: Sendable, Hashable {
    /// The theme's default for the role (foreground, background, or the foreground for the underline).
    case `default`
    /// One of the 256 indexed colours: 0–15 from the theme, 16–231 the 6×6×6 cube, 232–255 greys.
    case indexed(UInt8)
    /// A truecolor value.
    case rgb(red: UInt8, green: UInt8, blue: UInt8)
}

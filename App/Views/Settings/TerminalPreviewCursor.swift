import AppKit
import CoreKit
import SwiftUI

/// The Settings terminal preview's cursor: one cell of `font` in the theme's cursor colour, drawn as the chosen shape
/// (a filled cell, a thin bar at its leading edge, or a thin line at its bottom). Steady: the preview shows the shape,
/// the terminals blink it.
struct TerminalPreviewCursor: View {
    let shape: TerminalCursorShape
    let color: Color
    let font: NSFont

    var body: some View {
        let cell = Self.cellSize(of: font)
        let thickness = Layout.terminalPreviewCursorThickness
        Rectangle()
            .fill(color)
            .frame(
                width: shape == .bar ? thickness : cell.width,
                height: shape == .underline ? thickness : cell.height
            )
            .frame(width: cell.width, height: cell.height, alignment: shape == .underline ? .bottom : .leading)
            .accessibilityHidden(true)
    }

    /// One monospaced cell of `font`: its advance, and the line height a terminal row takes.
    static func cellSize(of font: NSFont) -> CGSize {
        CGSize(width: font.maximumAdvancement.width, height: ceil(font.ascender - font.descender + font.leading))
    }
}

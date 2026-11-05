import CoreGraphics
import CoreKit
import TerminalCore

extension TerminalRenderColors {
    /// `color` drawn at its alpha over the opaque `background` (source-over), as an opaque colour: the theme's
    /// selection colour may be translucent (`TerminalTheme.selection`), the renderer fills with opaque colours.
    static func composited(_ color: CoreKit.TerminalColor, over background: CoreKit.TerminalColor) -> TerminalRGB {
        rgb(background).blended(toward: rgb(color), fraction: CGFloat(color.alpha))
    }
}

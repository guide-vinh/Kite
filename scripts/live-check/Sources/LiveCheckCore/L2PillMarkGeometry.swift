import CoreGraphics
import Foundation

/// Where a terminal pill's leading mark is (L2.ai.codexPill), from the pill's AX frame and the app's layout
/// (`TerminalTabButton`: horizontal padding, then the mark, vertically centred in the pill), and that box in the
/// pixels of a window screenshot (`screencapture -l -o`: the window's bounds at the screen's scale).
public enum L2PillMarkGeometry {
    /// The mark's box in global points. The pill's AX height over `Limits.pillHeight` is the UI text size's scale.
    public static func markBox(pill: CGRect) -> CGRect {
        let scale = pill.height / Limits.pillHeight
        return CGRect(
            x: pill.minX + Limits.pillHorizontalPadding * scale,
            y: pill.minY + Limits.pillMarkVerticalInset * scale,
            width: Limits.pillMarkBoxWidth * scale,
            height: pill.height - 2 * Limits.pillMarkVerticalInset * scale
        )
    }

    /// `box` (global points) in the pixels of a screenshot, `imageWidth` pixels wide, of the window at `window`;
    /// `nil` for a zero-width window.
    public static func pixelBox(_ box: CGRect, window: CGRect, imageWidth: Int) -> CGRect? {
        guard window.width > 0 else { return nil }
        let scale = CGFloat(imageWidth) / window.width
        return CGRect(
            x: ((box.minX - window.minX) * scale).rounded(),
            y: ((box.minY - window.minY) * scale).rounded(),
            width: (box.width * scale).rounded(),
            height: (box.height * scale).rounded()
        )
    }
}

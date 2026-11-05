import SwiftUI

/// The Floating Glass colours (`docs/design/floating-glass/spec.md` §10, `docs/design/themes/shell.py`): the shell,
/// the panels' edge and shadows, chips, glass plates and the scrim.
extension Palette {
    /// The shell's flat colour: the glass without its material (Reduce Transparency, the Transparency setting off,
    /// High Contrast).
    var shellBackground: Color {
        asset(.shellBackground)
    }

    /// The sky at the top of the shell (`ShellGlassBackground` fades it to clear).
    var shellGlow: Color {
        asset(.shellGlow)
    }

    /// The floating panels' 1 pt inner border.
    var panelStroke: Color {
        asset(.panelStroke)
    }

    /// The tight contact shadow (panels, chips, popovers).
    var chipShadow: Color {
        asset(.chipShadow)
    }

    /// A raised chip's 1 pt inner highlight.
    var chipHighlight: Color {
        asset(.chipHighlight)
    }

    /// A raised chip's fill.
    var chipFill: Color {
        asset(.chipFill)
    }

    /// The hover plate on the glass.
    var hoverFill: Color {
        asset(.hoverFill)
    }

    /// The pressed plate on the glass.
    var pressedFill: Color {
        asset(.pressedFill)
    }

    /// The popovers' ambient shadow.
    var overlayShadow: Color {
        asset(.overlayShadow)
    }

    /// The dimming behind the search popups.
    var scrim: Color {
        asset(.scrim)
    }

    /// The Modified (M) status letter.
    var statusModifiedText: Color {
        asset(.statusModifiedText)
    }
}

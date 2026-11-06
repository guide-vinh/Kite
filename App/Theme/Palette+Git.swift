import SwiftUI

/// The step 29 git colours (`docs/design/git/spec.md` §9; `docs/design/themes/git.py`). Round 1 draws none of them
/// directly; the Changes panel, the commit area and the diff tab do (rounds 2–4).
extension Palette {
    var diffAddedBackground: Color {
        asset(.diffAddedBackground)
    }

    var diffAddedEmphasis: Color {
        asset(.diffAddedEmphasis)
    }

    var diffRemovedBackground: Color {
        asset(.diffRemovedBackground)
    }

    var diffRemovedEmphasis: Color {
        asset(.diffRemovedEmphasis)
    }

    var diffAddedText: Color {
        asset(.diffAddedText)
    }

    var diffRemovedText: Color {
        asset(.diffRemovedText)
    }

    var diffGutterAdded: Color {
        asset(.diffGutterAdded)
    }

    var diffGutterRemoved: Color {
        asset(.diffGutterRemoved)
    }

    var diffHunkBackground: Color {
        asset(.diffHunkBackground)
    }

    var diffHunkText: Color {
        asset(.diffHunkText)
    }

    var commitFieldBackground: Color {
        asset(.commitFieldBackground)
    }

    var commitLengthWarn: Color {
        asset(.commitLengthWarn)
    }

    var commitLengthOver: Color {
        asset(.commitLengthOver)
    }
}

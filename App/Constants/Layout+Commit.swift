import CoreGraphics

/// Sizes of the commit area (`docs/design/git/spec.md` §6).
extension Layout {
    /// The message field's height with one line (spec: 76)…
    static let commitFieldMinHeight: ScalableLength = 76
    /// …and the most it grows to before its text scrolls (spec: 160).
    static let commitFieldMaxHeight: ScalableLength = 160
    /// The field's text, inside its plate.
    static let commitFieldHorizontalPadding: ScalableLength = 11
    static let commitFieldTopPadding: ScalableLength = 9
    /// The meta row (hint, counter) under the text.
    static let commitMetaHeight: ScalableLength = 22
    /// Under the meta row's text.
    static let commitMetaBottomPadding: ScalableLength = 6
    /// The focus ring outside the field (spec: 2 pt `AccentColor`).
    static let commitFieldFocusRingWidth: CGFloat = 2
    /// The placeholder's opacity (spec: `SecondaryLabel`@0.8).
    static let commitPlaceholderOpacity: Double = 0.8
    /// Above the area's first part, under the hairline (spec: 8).
    static let commitAreaTopPadding: ScalableLength = 8
    /// Left and right of the area, so its edges meet the rows' plates.
    static let commitAreaHorizontalPadding: ScalableLength = 8
    /// Under the area's last part. The spec's 0 would seat the button on the window's edge; G05–G08 keep a margin.
    static let commitAreaBottomPadding: ScalableLength = 12
    /// Between the area's parts.
    static let commitAreaSpacing: ScalableLength = 8
    /// The rows of the Changes list that stay when the area grows.
    static let commitListMinHeight: ScalableLength = 48
    /// The line under the bar (spec: 24).
    static let commitLineHeight: ScalableLength = 24
    /// The glyph-to-text gap of the line and the toast.
    static let commitLineGap: ScalableLength = 5
    /// The toast (spec: 32).
    /// The least of a success text's subject worth showing; under it the subject and its separator drop whole.
    static let commitSuccessTailMinWidth: ScalableLength = 48
    static let commitToastHeight: ScalableLength = 32
    static let commitToastPadding: ScalableLength = 10
    /// Between the toast and the commit area.
    static let commitToastBottomInset: ScalableLength = 8
    /// The key cap on the button (spec: white@0.20 plate).
    static let commitKeyCapOpacity: Double = 0.2
    static let commitKeyCapHorizontalPadding: ScalableLength = 5
    static let commitKeyCapVerticalPadding: ScalableLength = 2
    static let commitButtonContentGap: ScalableLength = 8
    /// Radius of the commit button (spec: 7).
    static let commitButtonRadius: CGFloat = 7
    /// The spinner on the button (`CommitSpinnerView`): its square, its stroke and the share of the circle it draws.
    static let commitSpinnerSize: ScalableLength = 12
    static let commitSpinnerLineWidth: ScalableLength = 1.5
    static let commitSpinnerArc: CGFloat = 0.75
    static let fullTurnDegrees: Double = 360
    /// The Amend switch (spec: 26 × 16).
    static let amendSwitchWidth: ScalableLength = 26
    static let amendSwitchHeight: ScalableLength = 16
    /// The switch's knob, inside its track.
    static let amendKnobInset: ScalableLength = 2
    /// Between the switch and its label.
    static let amendToggleGap: ScalableLength = 6
    /// The plate around an active toggle (spec: `SunFill`, radius 6).
    static let amendPlateRadius: CGFloat = 6
    static let amendPlateHorizontalPadding: ScalableLength = 6
    static let amendPlateVerticalPadding: ScalableLength = 4
    /// The disabled toggle.
    static let amendDisabledOpacity: Double = 0.45
    /// Width of the amend confirmation (G04: as the discard card).
    static let amendCardWidth: ScalableLength = 440
    /// The failure card's padding and the gap between its parts.
    static let commitFailurePadding: ScalableLength = 10
    static let commitFailureSpacing: ScalableLength = 6
    /// The title-to-× gap of the failure card's header: under `commitLineGap` so the title keeps one line in the
    /// narrowest sidebar (Medium and Large).
    static let commitFailureDismissGap: ScalableLength = 3
    /// Between the card's two links.
    static let commitFailureLinkGap: ScalableLength = 10
    /// The padding of the output box.
    static let commitOutputPadding: ScalableLength = 7
    /// The fade at the bottom of a failure output with more text below (about two lines)…
    static let commitOutputFadeHeight: ScalableLength = 28
    /// …and how far from the end of the box counts as the end.
    static let commitOutputFadeEndSlack: CGFloat = 1
    /// A hint is at most `Limits.commitHintLines` lines; this slack on the line height absorbs rounding, well under a
    /// line.
    static let commitHintHeightSlackLines: CGFloat = 0.5
}

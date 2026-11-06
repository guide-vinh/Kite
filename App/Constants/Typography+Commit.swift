import SwiftUI

/// Type of the commit area (`docs/design/git/spec.md` §6).
extension Typography {
    /// The message's summary and the placeholder (13).
    static let commitSummary = FontToken(size: TypeRamp.body)
    /// The message's body, after the first blank line (12).
    static let commitBody = FontToken(size: TypeRamp.small)
    /// The hint in the field's meta row (10.5).
    static let commitHint = FontToken(size: TypeRamp.caption)
    /// "Amending a1b2c3d" (10.5 medium).
    static let commitAmending = FontToken(size: TypeRamp.caption, weight: .medium)
    /// The counter up to the soft limit (SF Mono 10.5)…
    static let commitCounter = FontToken(size: TypeRamp.caption, design: .monospaced)
    /// …and past it (semibold).
    static let commitCounterOver = FontToken(size: TypeRamp.caption, weight: .semibold, design: .monospaced)
    /// The Amend label (11.5).
    static let amendLabel = FontToken(size: TypeRamp.hint)
    /// The success line and the toast (11.5 medium), and their glyph (13).
    static let commitSuccess = FontToken(size: TypeRamp.hint, weight: .medium)
    static let commitSuccessGlyph = FontToken(size: TypeRamp.body)
    /// The hint under the bar (11).
    static let commitBarHint = FontToken(size: TypeRamp.secondary)
    /// The failure card's title (12 semibold), its glyph (13) and its sentence (11.5).
    static let commitFailureTitle = FontToken(size: TypeRamp.small, weight: .semibold)
    static let commitFailureGlyph = FontToken(size: TypeRamp.body)
    static let commitFailureMessage = FontToken(size: TypeRamp.hint)
    /// The card's links (11.5 medium).
    static let commitFailureLink = FontToken(size: TypeRamp.hint, weight: .medium)
    /// "Amending" glyph (11).
    static let commitAmendingGlyph = FontToken(size: TypeRamp.secondary)
}

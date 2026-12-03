import CoreGraphics

/// Sizes of the Terms & Conditions dialog (TERMS). Scalable lengths follow the UI text size (ADR 0036).
extension Layout {
    /// The dialog's width: the terms' paragraphs in comfortable lines at Medium.
    static let termsSheetWidth: ScalableLength = 520
    /// The terms' box height before it scrolls (the full text fits at Medium; larger sizes scroll).
    static let termsTextHeight: ScalableLength = 300
    /// Inside the terms' box.
    static let termsBoxPadding: ScalableLength = 12
}

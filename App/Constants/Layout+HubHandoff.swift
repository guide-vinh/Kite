import CoreGraphics

/// Sizes of Send to Coordinator…'s sheet (G9). Scalable lengths follow the UI text size (ADR 0036).
extension Layout {
    /// The sheet's width: room for the typed line and the file's lines at Medium.
    static let hubHandoffSheetWidth: ScalableLength = 560
    /// The file preview's tallest before it scrolls.
    static let hubHandoffPreviewMaxHeight: ScalableLength = 220
    /// Inside the typed line's and the file preview's boxes.
    static let hubHandoffBoxPadding: ScalableLength = 8
}

/// Sizes of the coordinator's introduction (HUBINTRO). Scalable lengths follow the UI text size (ADR 0036).
extension Layout {
    /// The sheet's width: the explanation in a few lines at Medium.
    static let coordinatorIntroSheetWidth: ScalableLength = 460
    /// The title's glyph (the rail tile's).
    static let coordinatorIntroGlyphSize: ScalableLength = 20
}

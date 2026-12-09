import EditorKit

/// A run of a Find in Files preview line with one look: its text (tabs expanded), its syntax role (`nil`: plain
/// foreground) and whether it is part of a match.
struct FindPreviewSegment: Equatable, Sendable {
    let text: String
    let role: SyntaxTokenRole?
    let isMatch: Bool
}

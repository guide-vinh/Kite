import CoreGraphics

/// Records how each Changes section header fitted. Only tests install one (`\.changesSectionHeaderProbe`).
@MainActor
final class GitSectionHeaderProbe {
    private(set) var titleWidths: [GitSectionKind: CGFloat] = [:]
    /// The sections whose link gave way to its glyph.
    private(set) var glyphLinks: Set<GitSectionKind> = []

    func measured(title width: CGFloat, of kind: GitSectionKind) {
        titleWidths[kind] = width
    }

    func showedGlyph(of kind: GitSectionKind) {
        glyphLinks.insert(kind)
    }
}

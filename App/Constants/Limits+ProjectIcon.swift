import CoreKit

/// Limits of the project icons in the rail, the project switcher and the recents (ADR 2026-11-30
/// project-rail-shows-the-project-icon).
extension Limits {
    /// Project icons are decoded to 96 px: the largest avatar (the rail's 32 pt at Extra Large, 1.3×) on a 2× screen
    /// is 84 px. At most 2 MiB per file and 4096 × 4096 pixels: a real app icon is a 1024 px PNG well under 1 MiB.
    static let projectIcons = ProjectIconLimits(
        pixelSize: 96, maxFileSize: 2 * 1024 * 1024, maxPixelCount: 4096 * 4096
    )
    /// A project icon fills its avatar when at least this share of its pixels is opaque (`ProjectIconFit`): a rounded
    /// app icon's transparent corners are about 5 % of it, a round mark's about 21 %.
    static let projectIconFillCoverage = 0.9
    /// A pixel at least this opaque counts as covered (as the trim's threshold, half opacity).
    static let projectIconOpaqueAlpha: UInt8 = 128
    /// Decoded project icons kept in memory (open projects and recents; about 36 KiB each).
    static let projectIconCacheSize = 64
}

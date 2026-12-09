/// What the Find in Files preview shows. While the next selection's file is read, the previous state stays (moving
/// the selection does not flash).
enum FindPreviewState: Equatable, Sendable {
    /// The lines around the selected match.
    case excerpt(FindPreviewExcerpt)
    /// A message instead of code.
    case notice(FindPreviewNotice)
}

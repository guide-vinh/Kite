import Foundation

/// Where `FileOpenRouter` opens a file that no open project holds while a project window is on screen.
enum OutsideFilePlacement: Sendable, Equatable {
    /// In the current window's active project (File > Open File…, FR-PRJ-11 case 2).
    case currentProject
    /// Its own project: the root of its git working tree, else its folder (Finder's "Open With", the Dock, `open -a`;
    /// ADR 2026-12-04-document-types).
    case ownProject
}

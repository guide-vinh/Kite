import Foundation

/// Finds a project's own app icon in a fixed, bounded list of well-known places inside its folder (an Xcode
/// `AppIcon.appiconset`, an `.icns`, a web favicon, an Android launcher icon, a root logo) and decodes it small.
/// Local files only: nothing is fetched, no project code runs, and no file is read through a symbolic link that leads
/// outside the folder. Disk work and decoding run off the caller's actor.
public protocol ProjectIconProviding: Sendable {
    /// The first icon of the list that decodes within `limits`; `nil` when the folder has none.
    func icon(for root: URL, limits: ProjectIconLimits) async -> ProjectIcon?

    /// Whether `event` (under `root`) may have added, changed or removed one of the places `icon(for:limits:)` looks
    /// in. Pure: decides from the event's folders alone.
    func mayChangeIcon(_ event: FileChangeEvent, root: URL) -> Bool
}

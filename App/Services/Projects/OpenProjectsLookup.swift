import Foundation

/// The rail's open projects for New AI Session's session names (`AISessionServices.openProjects`, HUB-C). The
/// workspace factory is built before the registry it feeds, so `AppEnvironment` sets `registry` right after making it
/// (held weakly, as `TerminalEditorLinkRouter.lookup`).
@MainActor
final class OpenProjectsLookup {
    weak var registry: WorkspaceRegistry?

    /// The open projects in rail order; none before the registry is set.
    var urls: [URL] {
        registry?.openProjectURLs ?? []
    }
}

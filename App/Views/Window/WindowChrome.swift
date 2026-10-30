/// How the window's title bar looks for the current content. Neither look draws a title band.
enum WindowChrome: Sendable, Equatable {
    /// Welcome screen: hidden title, transparent title bar, no toolbar, content under it (only the traffic lights
    /// show).
    case welcome
    /// Open project: hidden title, transparent title bar and an empty `.unifiedCompact` toolbar, with full-size
    /// content, so the sidebar's top row holds the traffic lights and the main column starts at the top edge with
    /// the editor tab strip (or an empty drag row) in the same row.
    case workspace
}

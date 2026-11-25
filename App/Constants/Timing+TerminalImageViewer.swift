/// Timing of the terminal's image viewer (G11).
extension Timing {
    /// How often the open image's file is checked for a change on disk (an agent re-rendered the same path): one
    /// `stat` off the main actor, only while the viewer is open.
    static let terminalImageReloadInterval: Duration = .milliseconds(500)
}

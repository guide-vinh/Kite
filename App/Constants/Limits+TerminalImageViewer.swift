/// Bounds of the terminal's image viewer (G11).
extension Limits {
    /// The last lines of a tab's output read for the images it printed (stepping, Open Last Image).
    static let terminalImageScanLines = 20000
    /// At most this many UTF-8 bytes of them (4 MiB): the text is read once per open, off the main actor's hot path.
    static let terminalImageScanBytes = 4 * 1024 * 1024
}

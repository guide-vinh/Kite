/// What the settings files say about the status line.
public enum StatusLineResolution: Sendable, Equatable {
    /// No file sets one: none is shown.
    case notConfigured
    case configured(StatusLineConfiguration)
    /// A file could not be read, is not valid JSON, or sets a `statusLine` in a form Kite does not know.
    case unreadable
}

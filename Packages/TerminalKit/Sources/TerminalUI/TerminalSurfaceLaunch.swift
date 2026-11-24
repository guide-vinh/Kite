import CoreKit

/// What one start of a `TerminalSurface` adds to its fixed configuration. A restart always uses the empty launch.
public struct TerminalSurfaceLaunch: Sendable, Equatable {
    /// The line typed at the shell's first prompt, as if the user typed it; `nil` types nothing.
    public var startupCommand: String?
    /// Output shown read-only above the shell's first prompt (a restored terminal); `nil` shows nothing.
    public var restoredScrollback: TerminalSavedScrollback?

    /// A launch that types `startupCommand` and shows `restoredScrollback`; both `nil` (the empty launch) by default.
    public init(startupCommand: String? = nil, restoredScrollback: TerminalSavedScrollback? = nil) {
        self.startupCommand = startupCommand
        self.restoredScrollback = restoredScrollback
    }
}

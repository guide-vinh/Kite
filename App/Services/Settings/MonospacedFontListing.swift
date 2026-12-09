/// Lists the installed monospaced font families the terminal can use (Settings > Terminal > Font).
///
/// Injected so tests use a fixed list instead of the machine's fonts.
@MainActor
protocol MonospacedFontListing {
    /// The installed monospaced families, sorted by name for display.
    func monospacedFamilies() -> [TerminalFontFamily]
}

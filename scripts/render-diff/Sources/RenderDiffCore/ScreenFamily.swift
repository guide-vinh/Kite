/// The screen a render file shows, without its variant: `hook-long-fern-extraLarge-dark.png` → `hook-long`.
public enum ScreenFamily {
    /// Appearances, locales, text sizes and theme ids (`ThemeID` raw values) that snapshot file names carry.
    public static let variantTokens: Set<String> = [
        "light", "dark", "en", "vi", "small", "medium", "large", "extraLarge",
        "kiteSky", "graphite", "paper", "fern", "dusk", "highContrast",
    ]
    static let separator: Character = "-"
    static let extensionSeparator: Character = "."

    /// The file name without its extension and variant tokens; the bare name when every token is a variant.
    public static func family(of fileName: String) -> String {
        let stem = fileName.lastIndex(of: extensionSeparator).map { String(fileName[..<$0]) } ?? fileName
        let kept = stem.split(separator: separator).filter { !variantTokens.contains(String($0)) }
        return kept.isEmpty ? stem : kept.joined(separator: String(separator))
    }
}

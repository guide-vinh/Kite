/// Weights of the Quick Open fuzzy score (`FuzzyMatcher`). Each matched character earns `match`, plus the bonus of
/// its position, plus `consecutive` when it directly follows the previous matched character; every gap between two
/// matched characters costs `gapOpen` plus `gapExtend` per character after the first.
public enum FuzzyScoring {
    public static let match: Int32 = 16
    /// The previous query character matched the text character just before this one (contiguous run).
    public static let consecutive: Int32 = 16
    /// The character starts the path or follows `/`.
    public static let pathStartBonus: Int32 = 12
    /// The character follows `_`, `-`, `.` or a space.
    public static let wordStartBonus: Int32 = 10
    /// An uppercase character after a lowercase one (camelCase hump).
    public static let camelHumpBonus: Int32 = 8
    /// The character is in the last path component (the file or folder name).
    public static let basenameBonus: Int32 = 6
    public static let gapOpen: Int32 = 4
    public static let gapExtend: Int32 = 1
    /// "No alignment" marker; far from `Int32.min` so adding bonuses never overflows.
    static let impossible: Int32 = .min / 4
}

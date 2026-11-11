/// Bounds of the Markdown block parser, so hostile input stays fast and shallow.
public enum MarkdownLimits {
    /// Container blocks (quotes, list items) nested deeper than this are not recognized: their lines are read as
    /// paragraph text. Real documents rarely nest beyond four; the bound keeps recursion and copying small.
    public static let maxNesting = 16
    /// Columns a GitHub table may have; a wider "table" is read as paragraph text.
    public static let maxTableColumns = 64
}

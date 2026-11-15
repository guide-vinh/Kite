import Foundation

/// Named numbers of the tool (counts, budgets, sizes).
public enum Limits {
    /// The click budget of brief UX1: one click, about 100 ms to a visible result.
    public static let clickBudgetMillis = 100.0
    /// A timing probe may cost at most this share of the budget, else the time it reports is not trustworthy.
    public static let maxProbeShare = 0.25
    /// Focus losses that end the run (brief LC1).
    public static let focusLossesEndingRun = 3
    /// Project switches per direction in L1.
    public static let switchesPerDirection = 20
    /// "+" clicks in L5.
    public static let plusClicks = 10
    /// Repeated close / stage clicks in L5 without moving the pointer.
    public static let repeatedClicks = 3
    /// The large L7 fixture: committed files and changed files (audit: ~20k files, ~500 changed).
    public static let largeRepoFiles = 20000
    public static let largeRepoChanged = 500
    public static let largeRepoFilesPerFolder = 200
    /// Files in the small fixtures' tree folder, so the tree can scroll in L1.
    public static let smallRepoTreeFiles = 80
    /// AX walk bounds.
    public static let axMaxDepth = 60
    public static let axMaxNodes = 20000
    /// Characters of an AX value kept in the dump.
    public static let dumpValuePrefix = 40
    /// Tolerance for "same frame" / "same scroll offset".
    public static let frameTolerance = 1.0
    public static let scrollTolerance = 0.01
    /// Where a click into a text area lands: this far right of its left edge (or its middle, if narrower) and this far
    /// below its top edge (on the first line).
    public static let textClickInsetX = 120.0
    public static let textClickInsetY = 12.0
    /// Wheel lines for the L1 tree scroll.
    public static let treeScrollLines: Int32 = -15
    /// The second window of L13 is made this much smaller than the first.
    public static let resizeDelta = 120.0
    /// Rows clicked one after another in L15.
    public static let paceRows = 5
    /// A click on "the empty right part" of a row lands this far inside its right edge (L6).
    public static let rowRightInset = 8.0
}

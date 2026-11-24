import CoreGraphics

/// How a menu bar line shares its width between its main text and the branch after it (step 52, DECISIONS
/// 2026-11-24 "the branch is shown once, in the group header"). Pure. The main text (a row's facts and activity, a
/// header's project name) gets its whole width first, up to the line's; the branch gets what is left after `gap`, at
/// most `maxWidth`, cut at its end. When less than `minWidth` is left, the branch is hidden (width 0) rather than shown
/// as a clipped letter or two. So the branch never cuts "Running Bash" or "Waiting: permission".
struct MenuBarLineSplit: Equatable {
    let main: CGFloat
    let branch: CGFloat

    init(
        available: CGFloat,
        mainIdeal: CGFloat,
        branchIdeal: CGFloat,
        gap: CGFloat,
        minWidth: CGFloat,
        maxWidth: CGFloat
    ) {
        let width = max(0, available)
        main = min(max(0, mainIdeal), width)
        let left = width - main - gap
        branch = left >= minWidth ? min(max(0, branchIdeal), maxWidth, left) : 0
    }

    var showsBranch: Bool {
        branch > 0
    }
}

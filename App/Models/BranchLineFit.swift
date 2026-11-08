/// One step of what the branch line gives up (git spec §1, brief 29B fix 3 F2). `ViewThatFits` tries a head's steps in
/// order, so each is taken only because the one before it measurably does not fit, and what matters least goes first.
/// Whatever is hidden stays in the tooltip and the accessibility label. Nothing overlaps.
enum BranchLineFit: Sendable, Equatable, Hashable {
    /// Everything, the name whole.
    case full
    /// The name whole with its phrase, and the pill.
    case withoutCounts
    /// The name whole without "Detached at" or "No commits yet", and the pill.
    case withoutPhrase
    /// The name truncated down to its floor (`Limits.branchNameMinimumCharacters`), and the pill.
    case truncated
    /// The name truncated down to its shorter floor (`Limits.branchNameCompactMinimumCharacters`), and the pill: only
    /// above the Medium text size (`steps(at:)`), so the pill stays at the scaled sidebar widths.
    case truncatedCompact
    /// The name alone, at its floor or wider.
    case withoutPill
    /// The name alone in whatever room there is: nothing else is left to give up.
    case belowFloor

    /// A branch: the pill goes before the name is crushed.
    static let branchSteps: [BranchLineFit] = [
        .full, .withoutCounts, .truncated, .truncatedCompact, .withoutPill, .belowFloor,
    ]
    /// A detached HEAD: the phrase goes before the pill, and the short hash is never cut (`BranchLineTitle`).
    static let detachedSteps: [BranchLineFit] = [.full, .withoutPhrase, .withoutPill]
    /// An unborn branch: the phrase goes first, then it is a branch name like any other.
    static let unbornSteps: [BranchLineFit] = [
        .full, .withoutCounts, .withoutPhrase, .truncated, .truncatedCompact, .withoutPill, .belowFloor,
    ]

    var showsCounts: Bool {
        self == .full
    }

    var showsPill: Bool {
        self != .withoutPill && self != .belowFloor
    }

    /// "Detached at" and "No commits yet" stay around the name, which then stays whole: the phrase is never cut.
    var showsPhrase: Bool {
        self == .full || self == .withoutCounts
    }

    /// The name may shrink, down to its floor.
    var keepsNameFloor: Bool {
        self == .truncated || self == .truncatedCompact || self == .withoutPill
    }

    /// Whether this step is used at `scale`: the compact floor only above Medium (Medium keeps its own steps).
    func isAvailable(at scale: UIScale) -> Bool {
        self != .truncatedCompact || scale.factor > TextScale.mediumFactor
    }
}

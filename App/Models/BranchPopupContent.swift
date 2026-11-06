import CoreKit
import Foundation

/// What the popup's list shows for a query (git spec §2): the rows, the create row and how many branches matched in
/// all. Pure: the clock and the language are given.
struct BranchPopupContent: Sendable, Equatable {
    /// The clock and language of one build.
    struct Environment {
        var now: Date
        var calendar: Calendar
        var bundle: Bundle = .main
        var locale: Locale = .current
    }

    /// At most `Limits.branchPopupRows`.
    var rows: [BranchPopupRow] = []
    /// `nil` for an empty query.
    var createRow: BranchCreateRow?
    /// The matches before the limit.
    var matchCount = 0

    /// More branches matched than the list holds: "Type to filter N branches".
    var isLimited: Bool {
        matchCount > rows.count
    }

    /// The rows the keyboard can reach: every row, then the create row while it is enabled.
    var selectableCount: Int {
        rows.count + (createRow?.isEnabled == true ? 1 : 0)
    }

    /// The name "Press ↩ to create it from" names; `nil` unless ↩ really creates: not for an invalid name, not while a
    /// merge or rebase blocks it.
    var emptySource: String? {
        createRow?.isEnabled == true ? createRow?.source : nil
    }

    /// Where the selection starts: the first row, or for the full list the first row that is not the current branch, so
    /// ↩ goes to the branch used before.
    func initialSelection(query: String) -> Int {
        guard query.isEmpty else {
            return 0
        }
        return rows.firstIndex { !$0.isCurrent } ?? 0
    }

    init() {}

    init(branches: [GitBranch], query: String, context: BranchPopupContext, environment: Environment) {
        let head = Self.headRow(context: context, query: query, environment: environment)
        let listed = context.isUnborn ? [] : branches
        let matches = BranchPopupFilter.matches(listed, query: query)
        let branchRows = matches.prefix(Limits.branchPopupRows - (head == nil ? 0 : 1)).map {
            Self.row($0, environment: environment)
        }
        rows = (head.map { [$0] } ?? []) + branchRows
        matchCount = matches.count + (head == nil ? 0 : 1)
        if !query.isEmpty {
            createRow = BranchCreateRow(
                name: query, source: context.sourceName,
                problem: BranchNameValidator.problem(with: query, existing: Self.names(branches, context: context)),
                isBlocked: context.isBlocked
            )
        }
    }

    /// The local branches a new name must not clash with: an unborn branch is not listed by git, but it is taken.
    private static func names(_ branches: [GitBranch], context: BranchPopupContext) -> [String] {
        let names = branches.map(\.name)
        return context.isUnborn ? names + [context.sourceName] : names
    }

    private static func row(_ match: BranchPopupFilter.Match, environment: Environment) -> BranchPopupRow {
        BranchPopupRow(
            kind: .branch,
            title: match.branch.name,
            subject: match.branch.subject,
            date: BranchRelativeDate.text(
                match.branch.lastCommitDate, now: environment.now, calendar: environment.calendar,
                bundle: environment.bundle, locale: environment.locale
            ),
            isCurrent: match.branch.isCurrent,
            highlights: match.highlights
        )
    }

    /// The row for a HEAD git does not list (detached commit, unborn branch), when the query matches it.
    private static func headRow(
        context: BranchPopupContext, query: String, environment: Environment
    ) -> BranchPopupRow? {
        switch context.head {
        case .detached, .unborn:
            let title = context.head.title(bundle: environment.bundle, locale: environment.locale)
            return BranchPopupFilter.highlights(of: query, in: title).map {
                BranchPopupRow(kind: .head, title: title, subject: "", date: "", isCurrent: true, highlights: $0)
            }
        case .branch, .unknown:
            return nil
        }
    }
}

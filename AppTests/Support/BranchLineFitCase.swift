import CoreKit
@testable import Kite
import Testing

/// One row of `BranchLineFitTests`' table: a head, an operation and a text size, and the step the line must place at
/// the default and the minimum sidebar width.
struct BranchLineFitCase: Sendable, CustomTestStringConvertible {
    enum Head: Sendable {
        case branch, detached, unborn

        var steps: [BranchLineFit] {
            switch self {
            case .branch: BranchLineFit.branchSteps
            case .detached: BranchLineFit.detachedSteps
            case .unborn: BranchLineFit.unbornSteps
            }
        }
    }

    let head: Head
    let operation: GitOperation
    let size: UITextSize
    let atDefault: BranchLineFit
    let atNarrow: BranchLineFit

    var testDescription: String {
        "\(head) \(operation) \(size)"
    }

    /// Measured in the real sidebar. Where a step is given up, the room really is too small: "main — No commits yet" at
    /// Extra Large needs a sidebar of about 290 pt.
    static let table: [BranchLineFitCase] = [
        .init(.branch, .none, .medium, .full, .withoutCounts),
        .init(.branch, .none, .extraLarge, .full, .withoutCounts),
        .init(.branch, .merging, .medium, .truncated, .withoutPill),
        .init(.branch, .merging, .extraLarge, .withoutCounts, .truncatedCompact),
        .init(.branch, .rebasing, .medium, .truncated, .withoutPill),
        .init(.branch, .rebasing, .extraLarge, .truncated, .truncatedCompact),
        .init(.detached, .none, .medium, .full, .full),
        .init(.detached, .none, .extraLarge, .full, .full),
        .init(.detached, .merging, .medium, .withoutPhrase, .withoutPhrase),
        .init(.detached, .merging, .extraLarge, .withoutPhrase, .withoutPhrase),
        .init(.detached, .rebasing, .medium, .withoutPhrase, .withoutPhrase),
        .init(.detached, .rebasing, .extraLarge, .withoutPhrase, .withoutPhrase),
        .init(.unborn, .none, .medium, .full, .withoutPhrase),
        .init(.unborn, .none, .extraLarge, .full, .withoutPhrase),
        .init(.unborn, .merging, .medium, .withoutPhrase, .withoutPhrase),
        .init(.unborn, .merging, .extraLarge, .withoutPhrase, .withoutPhrase),
        .init(.unborn, .rebasing, .medium, .withoutPhrase, .withoutPhrase),
        .init(.unborn, .rebasing, .extraLarge, .withoutPhrase, .withoutPhrase),
    ]

    private init(
        _ head: Head,
        _ operation: GitOperation,
        _ size: UITextSize,
        _ atDefault: BranchLineFit,
        _ atNarrow: BranchLineFit
    ) {
        self.head = head
        self.operation = operation
        self.size = size
        self.atDefault = atDefault
        self.atNarrow = atNarrow
    }
}

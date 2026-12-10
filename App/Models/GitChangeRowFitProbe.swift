import CoreGraphics

/// Records what each Changes row last placed (`GitChangeRowLine`). Only tests install one (`\.changesRowFitProbe`).
@MainActor
final class GitChangeRowFitProbe {
    /// One row's placement.
    struct Placement: Equatable {
        let fit: GitChangeRowFit
        let widths: GitChangeRowFit.Widths
        let available: CGFloat
    }

    private(set) var placements: [GitChangeRowID: Placement] = [:]

    func placed(
        _ fit: GitChangeRowFit,
        widths: GitChangeRowFit.Widths,
        available: CGFloat,
        row: GitChangeRowID
    ) {
        placements[row] = Placement(fit: fit, widths: widths, available: available)
    }
}

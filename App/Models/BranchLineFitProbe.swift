import CoreGraphics

/// Records which `BranchLineFit` the branch line placed and how wide its title came out: `ViewThatFits`' choice cannot
/// be seen from outside. Only tests install one (`\.branchLineFitProbe`).
@MainActor
final class BranchLineFitProbe {
    private(set) var fit: BranchLineFit?
    private(set) var titleWidth: CGFloat = 0

    func placed(_ fit: BranchLineFit, titleWidth: CGFloat) {
        self.fit = fit
        self.titleWidth = titleWidth
    }
}

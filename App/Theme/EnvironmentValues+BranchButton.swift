import SwiftUI

extension EnvironmentValues {
    /// Fixes the branch button's plate: hover, pressed and focus cannot be reached without real input, so the snapshot
    /// suite sets it. `nil` in the app.
    @Entry var branchButtonPlateOverride: BranchButtonPlateState?

    /// `nil` in the app.
    @Entry var branchLineFitProbe: BranchLineFitProbe?
}

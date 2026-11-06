import SwiftUI

extension EnvironmentValues {
    /// Shows this Changes row as hovered without a pointer (snapshot evidence).
    @Entry var changesRowHoverOverride: GitChangeRowID?
    /// Shows this row action as pressed (snapshot evidence).
    @Entry var changesRowPressedOverride: GitChangeRowAction?
    /// Hears what each Changes row placed (tests).
    @Entry var changesRowFitProbe: GitChangeRowFitProbe?
    /// Hears how each Changes section header fitted (tests).
    @Entry var changesSectionHeaderProbe: GitSectionHeaderProbe?
}

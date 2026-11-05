@testable import Kite
import SwiftUI

/// The split view `DividerPositionerHarness` shows: its sidebar column holds a `SplitViewDividerPositioner` that reads
/// the harness's request, and its visibility follows the harness.
struct DividerPositionerHarnessView: View {
    @Bindable var harness: DividerPositionerHarness

    var body: some View {
        NavigationSplitView(columnVisibility: $harness.columnVisibility) {
            Color.clear
                .background {
                    SplitViewDividerPositioner(
                        position: harness.position, trailingMinimum: DividerPositionerHarness.trailingMinimum,
                        isColumnShown: harness.columnVisibility != .detailOnly, logger: nil,
                        onApplied: harness.requestApplied
                    )
                    .frame(width: 0, height: 0)
                }
                .navigationSplitViewColumnWidth(
                    min: DividerPositionerHarness.columnMinimum,
                    ideal: DividerPositionerHarness.columnIdeal,
                    max: DividerPositionerHarness.columnMaximum
                )
        } detail: {
            Color.clear.navigationSplitViewColumnWidth(
                min: DividerPositionerHarness.trailingMinimum, ideal: DividerPositionerHarness.trailingMinimum
            )
        }
    }
}

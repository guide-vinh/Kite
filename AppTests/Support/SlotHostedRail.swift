@testable import Kite
import Observation
import SwiftUI

/// A project's views hosted as the app hosts them (`ProjectSlotHost`, with the rail and collapsed unless the rail says
/// otherwise), at a text size the test changes live (`state`; RAILINITIALS).
struct SlotHostedRail: View {
    /// The hosted text size.
    @MainActor
    @Observable
    final class State {
        var size: UITextSize

        init(size: UITextSize) {
            self.size = size
        }
    }

    let state: State
    let workspace: WorkspaceViewModel
    let rail: ProjectRailViewModel

    var body: some View {
        ProjectSlotHost(workspace: workspace, isShown: true)
            .environment(\.projectRail, rail)
            .environment(\.uiScale, state.size.scale)
    }
}

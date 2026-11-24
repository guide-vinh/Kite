import SwiftUI

extension EnvironmentValues {
    /// The app-wide sessions board (G3), set by each project window (`KiteApp`); `nil` shows no board (previews and
    /// tests that render a workspace on its own).
    @Entry var sessionsBoard: SessionsBoardViewModel?
}

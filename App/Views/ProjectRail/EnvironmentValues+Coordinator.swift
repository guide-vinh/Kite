import SwiftUI

extension EnvironmentValues {
    /// The app's coordinator launcher (step 52), set on every project window; `nil` (renders, tests) draws the rail's
    /// coordinator tile without an action.
    @Entry var coordinatorLauncher: CoordinatorLauncher?
}

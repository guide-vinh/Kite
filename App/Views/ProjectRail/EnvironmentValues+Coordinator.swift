import SwiftUI

extension EnvironmentValues {
    /// The app's coordinator introduction and launch (step 52, HUBINTRO), set on every project window and the Welcome
    /// window; `nil` (renders, tests) draws the rail's coordinator tile without an action or state.
    @Entry var coordinatorIntro: CoordinatorIntroViewModel?
}

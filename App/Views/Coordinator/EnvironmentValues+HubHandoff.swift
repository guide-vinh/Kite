import SwiftUI

extension EnvironmentValues {
    /// The app's Send to Coordinator… (G9), set on every project window; `nil` (renders, most tests) leaves the menu
    /// items out.
    @Entry var hubHandoff: HubHandoffViewModel?
}

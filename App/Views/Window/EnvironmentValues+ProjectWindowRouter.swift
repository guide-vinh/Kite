import SwiftUI

extension EnvironmentValues {
    /// The app's project open choke point (`ProjectWindowRouter`), set by `KiteApp` on every window's root; `nil` in
    /// renders and tests that host a view on its own (their presenters open nothing).
    @Entry var projectWindowRouter: ProjectWindowRouter?
}

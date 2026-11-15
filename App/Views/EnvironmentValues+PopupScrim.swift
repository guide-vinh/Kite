import SwiftUI

extension EnvironmentValues {
    /// How a popup card's scrim treats clicks (`PopupScrimBehavior`, UX1-05, UX1-06), set per card by
    /// `ProjectWindowContent`.
    @Entry var popupScrimBehavior = PopupScrimBehavior()
}

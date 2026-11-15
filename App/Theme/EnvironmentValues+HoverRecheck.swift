import SwiftUI

extension EnvironmentValues {
    /// The enclosing strip's or list's items, as a token: tabs and rows recheck their hover when it changes
    /// (`HoverRecheckModifier`, UX1-08).
    @Entry var hoverRecheckToken: HoverRecheckToken = .none
}

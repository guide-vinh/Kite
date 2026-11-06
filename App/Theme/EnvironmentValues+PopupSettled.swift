import SwiftUI

extension EnvironmentValues {
    /// `false` inside a popup card while its appear animation runs (`QuickOpenCard`); `true` everywhere else.
    @Entry var popupHasSettled = true
}

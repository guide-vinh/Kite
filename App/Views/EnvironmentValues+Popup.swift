import SwiftUI

extension EnvironmentValues {
    /// The height of the window content (below the title-bar row) a popup card sits in, set by `QuickOpenCard` for its
    /// content, so a list card gives its list the room the window leaves (`PopupGeometry.listMaxHeight`). Unbounded
    /// outside a card: the list takes its whole budget.
    @Entry var popupContentHeight: CGFloat = .infinity

    /// `nil` in the app.
    @Entry var popupCardFrameProbe: PopupCardFrameProbe?
}

extension View {
    /// Calls `action` with this view's height whenever it changes (`PopupCardFit`).
    func popupHeightChange(_ action: @escaping (CGFloat) -> Void) -> some View {
        onGeometryChange(for: CGFloat.self) { $0.size.height } action: { action($0) }
    }
}

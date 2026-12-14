import SwiftUI

extension EnvironmentValues {
    /// Opens files and folders dropped on a window (`DroppedItemsOpener`), set by `KiteApp` on every window's root;
    /// `nil`
    /// in renders and tests that host a view on its own (their drop areas take nothing).
    @Entry var droppedItems: DroppedItemsOpener?
}

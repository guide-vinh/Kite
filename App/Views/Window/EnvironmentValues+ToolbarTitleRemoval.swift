import SwiftUI

extension EnvironmentValues {
    /// Which branch `WindowChromeModifier` uses to remove the toolbar's title item. Defaults to the one this system
    /// supports; hosted tests set it to force the macOS 14 branch on a newer system.
    @Entry var toolbarTitleRemoval = ToolbarTitleRemoval.current
}

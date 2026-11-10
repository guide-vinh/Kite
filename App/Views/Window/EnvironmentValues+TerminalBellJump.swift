import SwiftUI

extension EnvironmentValues {
    /// The maximized terminal header's bell button for another project of the window (`TerminalBellJump`), set by
    /// `ProjectWindowView`; `nil`: no button.
    @Entry var terminalBellJump: TerminalBellJump?
}

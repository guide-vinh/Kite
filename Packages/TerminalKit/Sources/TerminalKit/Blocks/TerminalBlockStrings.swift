import Foundation

/// The command-block strings of the terminal views (`Resources/Localizable.xcstrings`, English + Vietnamese; brief 49
/// Peer 4): the failure mark's tooltip and the terminal's context menu.
enum TerminalBlockStrings {
    /// Every key of the catalog this type uses (the localization test checks the catalog against it).
    static let keys = [
        "terminal.failureMark.tooltip", "terminal.contextMenu.copy", "terminal.contextMenu.paste",
        "terminal.contextMenu.selectLastOutput", "terminal.contextMenu.copyLastOutput",
        "terminal.contextMenu.copyClean", "terminal.contextMenu.openImage", "terminal.contextMenu.quickLook",
    ]

    /// The tooltip of a failed command's mark, e.g. "Exit status 1".
    static func failureTooltip(exitStatus: Int32) -> String {
        let status = Int(exitStatus)
        return String(localized: "terminal.failureMark.tooltip", defaultValue: "Exit status \(status)", bundle: .module)
    }

    static var copy: String {
        String(localized: "terminal.contextMenu.copy", defaultValue: "Copy", bundle: .module)
    }

    /// Step 50 A11: Copy without box borders, agent markers and trailing spaces.
    static var copyClean: String {
        String(localized: "terminal.contextMenu.copyClean", defaultValue: "Copy Clean", bundle: .module)
    }

    /// G11: on a printed image path, shows it in Kite's image viewer.
    static var openImage: String {
        String(localized: "terminal.contextMenu.openImage", defaultValue: "Open Image", bundle: .module)
    }

    /// G11: on a printed image path, shows it in the system Quick Look panel.
    static var quickLook: String {
        String(localized: "terminal.contextMenu.quickLook", defaultValue: "Quick Look", bundle: .module)
    }

    static var paste: String {
        String(localized: "terminal.contextMenu.paste", defaultValue: "Paste", bundle: .module)
    }

    static var selectLastOutput: String {
        String(
            localized: "terminal.contextMenu.selectLastOutput", defaultValue: "Select Output of Last Command",
            bundle: .module
        )
    }

    static var copyLastOutput: String {
        String(
            localized: "terminal.contextMenu.copyLastOutput", defaultValue: "Copy Output of Last Command",
            bundle: .module
        )
    }
}

import Foundation

/// The "new output below" pill's strings (`Resources/Localizable.xcstrings`, English + Vietnamese; brief KX-05).
enum TerminalNewOutputStrings {
    /// The bundle holding the catalog (TerminalKit's resources).
    static var bundle: Bundle {
        .module
    }

    /// Every key of this group (the localization test checks the catalog against the keys of every group).
    static let keys = ["terminal.newOutput.title", "terminal.newOutput.help"]

    /// The pill's label, followed by a down arrow.
    static var title: String {
        String(localized: "terminal.newOutput.title", defaultValue: "New output", bundle: .module)
    }

    /// The pill's tooltip and accessibility help.
    static var help: String {
        String(
            localized: "terminal.newOutput.help",
            defaultValue: "Scroll to the bottom to see the new output",
            bundle: .module
        )
    }
}

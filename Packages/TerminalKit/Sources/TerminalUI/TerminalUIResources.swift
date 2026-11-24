import Foundation

/// The TerminalUI resource bundle, which holds the `TerminalUI` strings table. Sources read it as `bundle: .module`;
/// this name lets the tests read the table per language.
enum TerminalUIResources {
    static var bundle: Bundle {
        .module
    }
}

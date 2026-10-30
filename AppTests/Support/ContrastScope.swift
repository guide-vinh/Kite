import AppKit
@testable import Kite

/// One theme in one appearance: what the contrast guard measures a pair in.
struct ContrastScope: Sendable, CustomStringConvertible {
    let theme: ThemeID
    let appearance: NSAppearance.Name

    var isDark: Bool {
        appearance == .darkAqua
    }

    var appearanceName: String {
        isDark ? "dark" : "light"
    }

    var description: String {
        "\(theme.rawValue) \(appearanceName)"
    }

    /// Every theme × light and dark.
    static var all: [ContrastScope] {
        ThemeID.allCases.flatMap { theme in
            [ContrastScope(theme: theme, appearance: .aqua), ContrastScope(theme: theme, appearance: .darkAqua)]
        }
    }

    /// This scope with another theme (same appearance).
    func with(theme other: ThemeID) -> ContrastScope {
        ContrastScope(theme: other, appearance: appearance)
    }
}

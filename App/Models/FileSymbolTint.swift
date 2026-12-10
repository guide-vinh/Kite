/// The colour role of a file-type symbol (Floating Glass spec §7): a small set of theme tokens, each measured on the
/// glass and the chip (`docs/design/themes/shell.py`, `FloatingGlassContrastPairs`).
enum FileSymbolTint: Sendable, Equatable {
    /// Folders: `AccentColor`.
    case folder
    /// Source code: `SyntaxString` (the spec's "code" role).
    case code
    /// Everything else: `SecondaryLabel`.
    case neutral

    /// The colour asset of the role.
    var asset: ColorAssetName {
        switch self {
        case .folder: .accentColor
        case .code: .syntaxString
        case .neutral: .secondaryLabel
        }
    }
}

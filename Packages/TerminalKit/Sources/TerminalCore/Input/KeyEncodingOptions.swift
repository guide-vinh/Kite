import Foundation

/// Terminal modes and user settings that change how keys are encoded.
public struct KeyEncodingOptions: Sendable, Equatable {
    /// DECCKM, `CSI ? 1 h`.
    public var applicationCursorKeys: Bool
    /// DECKPAM `ESC =` / DECKPNM `ESC >`.
    public var applicationKeypad: Bool
    /// LNM, `CSI 20 h`: Enter sends CR LF.
    public var newLineMode: Bool
    public var optionAsMeta: OptionAsMeta
    public var backspace: BackspaceEncoding
    public var forwardDelete: ForwardDeleteEncoding

    public init(
        applicationCursorKeys: Bool = false,
        applicationKeypad: Bool = false,
        newLineMode: Bool = false,
        optionAsMeta: OptionAsMeta = .left,
        backspace: BackspaceEncoding = .delete,
        forwardDelete: ForwardDeleteEncoding = .vt220
    ) {
        self.applicationCursorKeys = applicationCursorKeys
        self.applicationKeypad = applicationKeypad
        self.newLineMode = newLineMode
        self.optionAsMeta = optionAsMeta
        self.backspace = backspace
        self.forwardDelete = forwardDelete
    }

    /// All modes off, left Option = Meta (DECISIONS 2026-11-04 Q3), Backspace = DEL, Delete = `CSI 3 ~`.
    public static let `default` = KeyEncodingOptions()
}

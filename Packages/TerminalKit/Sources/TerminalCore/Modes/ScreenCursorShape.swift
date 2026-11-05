import Foundation

/// The cursor shape set by DECSCUSR (`CSI Ps SP q`), TE-SEQ-21.
public enum ScreenCursorShape: Sendable, Equatable {
    case block
    case underline
    case bar
}

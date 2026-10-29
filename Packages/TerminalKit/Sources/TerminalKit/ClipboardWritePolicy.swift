/// Whether programs in the terminal may write the clipboard with OSC 52 (`ESC ] 52 ; c ; <base64> BEL`).
///
/// Clipboard *reads* via OSC 52 are never allowed and have no policy.
public enum ClipboardWritePolicy: Sendable, Equatable {
    /// Reject every OSC 52 write (the default).
    case deny
    /// Pass OSC 52 writes to the injected `ClipboardWriting`.
    case allow
}

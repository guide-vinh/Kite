/// The line breaks found in a text file.
///
/// A file without any line break is `lf`. `mixed` means more than one kind was found; such text is kept exactly as
/// read (not normalized) so untouched lines round-trip byte for byte.
public enum LineEnding: Sendable, Equatable, Hashable, CaseIterable {
    /// `\n`
    case lf
    /// `\r\n`
    case crlf
    /// `\r`
    case cr
    /// More than one of the kinds above.
    case mixed
}

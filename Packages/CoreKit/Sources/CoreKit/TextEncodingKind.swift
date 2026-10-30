/// The Unicode encoding a text file is stored in.
public enum TextEncodingKind: Sendable, Equatable, Hashable, CaseIterable {
    case utf8
    case utf16LittleEndian
    case utf16BigEndian
}

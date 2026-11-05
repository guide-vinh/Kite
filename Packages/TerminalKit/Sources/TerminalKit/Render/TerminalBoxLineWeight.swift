/// The weight of one arm of a box-drawing line (U+2500–U+257F, TE-REN-03).
enum TerminalBoxLineWeight: Sendable, Equatable {
    case none
    case light
    case heavy
    /// Two light lines with a light-line gap between them.
    case double

    /// The table code of this weight: `.` none, `l` light, `h` heavy, `d` double.
    init?(code: Character) {
        switch code {
        case ".": self = .none
        case "l": self = .light
        case "h": self = .heavy
        case "d": self = .double
        default: return nil
        }
    }
}

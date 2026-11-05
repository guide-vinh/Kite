import Foundation

/// The parameter of ED (`CSI Ps J`) and EL (`CSI Ps K`) (ECMA-48 §8.3.39, §8.3.41; xterm `ctlseqs`).
enum EraseExtent: Int {
    /// From the cursor to the end (default).
    case toEnd = 0
    /// From the start to the cursor, inclusive.
    case toStart = 1
    /// Everything.
    case all = 2
    /// ED only: the scrollback (the screen is untouched).
    case scrollback = 3
}

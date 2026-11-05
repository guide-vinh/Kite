/// What a Floating Glass chip sits on: it decides the hover plate (spec §5, §9 "glass lights up, panels dim"). On the
/// glass and on the editor's tab band the hover plate is `HoverFill`; on the terminal panel it is one step down,
/// `TabStripBackground` (`HoverFill` on `TerminalBackground` measured 1.02:1 in light, Fable review of piece B).
enum ChipSurface: Sendable, Equatable {
    /// The shell (navigator chips, buttons on the glass).
    case glass
    /// The editor panel's tab band (`TabStripBackground`).
    case band
    /// The terminal panel (`TerminalBackground`).
    case terminalPanel

    /// The hover plate's fill on this surface.
    var hoverFill: ColorAssetName {
        self == .terminalPanel ? .tabStripBackground : .hoverFill
    }
}

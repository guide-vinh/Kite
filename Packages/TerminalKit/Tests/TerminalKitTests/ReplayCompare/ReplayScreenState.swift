/// What the replay comparison reads from one emulator at a checkpoint (brief T16 B2): the visible screen (which one,
/// its text per row with trailing blanks removed, the attributes per cell), the cursor, and the comparable modes.
struct ReplayScreenState: Equatable, Sendable {
    var isAlternateScreen = false
    var rows: [String] = []
    /// `styles[row][column]`.
    var styles: [[ReplayCellStyle]] = []
    var cursorRow = 0
    var cursorColumn = 0
    var cursorVisible = true
    /// The value of each mode of `ReplayModes.compared`.
    var modes: [Int: Bool] = [:]
}

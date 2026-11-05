/// A pixel range across one axis of a cell (see `TerminalBoxAxis`): arms from the far edge start at `lower`, arms
/// from the near edge stop at `upper`.
struct TerminalBoxBand: Sendable, Equatable {
    let lower: Int
    let upper: Int
}

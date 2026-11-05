/// How the grid view's pixels last reached their destination (brief T17 round B5; read by tests).
enum TerminalDrawPath: Equatable {
    /// AppKit's display cycle: the backing store, brought up to date, became the layer's contents (`updateLayer()`).
    case layerContents
    /// `draw(_:)` copied from the backing store (a bitmap context the store can reproduce, e.g. `cacheDisplay`).
    case backingStore
    /// `draw(_:)` drew these rows straight into its context (a context the store cannot serve).
    case direct(rows: Range<Int>)
}

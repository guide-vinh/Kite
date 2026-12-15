/// Timing of Quick Look from the Files tree (TREEQL).
extension Timing {
    /// A letter typed in the tree less than this long ago is a type-select in progress: Space then belongs to the
    /// typed name and does not open Quick Look (Finder behaves the same way).
    static let treeTypeSelectWindow: Duration = .seconds(1)
}

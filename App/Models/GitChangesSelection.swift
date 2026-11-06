/// The Changes list's selection rules that do not need the view model (pure).
enum GitChangesSelection {
    /// Where the selection goes when none of `selection` is left in `new` (the rows were staged, say): the row after
    /// the first selected one in the same section, or that section's last row, so Space can go on from where it was.
    static func successor(
        of selection: Set<GitChangeRowID>,
        old: GitStatusPresentation,
        new: GitStatusPresentation
    ) -> GitChangeRowID? {
        let newIDs = Set(new.sections.flatMap(\.rows).map(\.rowID))
        for section in old.sections {
            guard let first = section.rows.firstIndex(where: { selection.contains($0.rowID) }) else {
                continue
            }
            if let next = section.rows[first...].first(where: { newIDs.contains($0.rowID) }) {
                return next.rowID
            }
            return new.rows(in: section.kind).last?.rowID
        }
        return nil
    }
}

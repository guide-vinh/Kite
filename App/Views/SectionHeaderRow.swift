import SwiftUI

/// A list's section header shown as the first row of its section instead of a List section header (the Run segment's
/// and the Changes list's headers; AUDIT3 RN6 follow-up):
/// a section header is an NSOutlineView group row, which merged the heading and its button into one accessibility
/// element whose press hid the section's rows, and which kept an old accessibility label. As a plain row the heading
/// is a heading (no press) and its button a button of its own. The row has no insets of its own (the header view keeps
/// its paddings), no separator, and cannot be selected.
struct SectionHeaderRow: ViewModifier {
    func body(content: Content) -> some View {
        content
            .listRowInsets(EdgeInsets())
            .listRowSeparator(.hidden)
            .selectionDisabled()
    }
}

extension View {
    /// This header is its section's first row (`SectionHeaderRow`).
    func sectionHeaderRow() -> some View {
        modifier(SectionHeaderRow())
    }
}

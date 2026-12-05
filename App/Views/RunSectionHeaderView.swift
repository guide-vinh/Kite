import SwiftUI

/// A Run segment section header (step 47), in the Changes section header's look (`GitSectionHeaderView`): the title in
/// 11 semibold `SecondaryLabel` and its count, then an optional trailing icon button (refresh, Run Again). The title
/// and count stay whole; the button keeps its place at the trailing edge.
struct RunSectionHeaderView: View {
    let title: Text
    var count: Int?
    var button: RunHeaderButton?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(alignment: .center, spacing: scale.length(Layout.rowInnerSpacing)) {
            heading
            Spacer(minLength: 0)
            if let button {
                Button(action: button.perform) {
                    Image(systemName: button.systemImage)
                }
                .buttonStyle(IconButtonStyle(surface: .glass, width: Layout.runRowButtonSize))
                .disabled(!button.isEnabled)
                .help(button.title)
                .accessibilityLabel(button.title)
            }
        }
        .foregroundStyle(palette.secondaryLabel)
        .padding(.leading, scale.length(Layout.runHeaderLeadingPadding))
        .padding(.trailing, scale.length(Layout.runHeaderTrailingPadding))
        .frame(minHeight: scale.length(Layout.runSectionHeaderHeight))
        .accessibilityElement(children: .contain)
    }

    /// The title and its count: one heading element with no action of its own (AUDIT3 RN6 follow-up); the button
    /// beside it is a separate element with its own label.
    private var heading: some View {
        HStack(alignment: .center, spacing: scale.length(Layout.rowInnerSpacing)) {
            title
                .uiFont(Typography.changeSectionTitle)
                .lineLimit(1)
                .fixedSize()
            if let count {
                Text(count, format: .number)
                    .uiFont(Typography.sectionCount)
                    .monospacedDigit()
                    .fixedSize()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

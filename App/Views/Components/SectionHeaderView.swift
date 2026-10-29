import SwiftUI

/// A sidebar section header: the title (subheadline bold, secondary) and its count in a subtle capsule (caption,
/// monospaced digits, primary on `quaternarySystemFill`). The capsule fits inside the header's text height.
struct SectionHeaderView: View {
    let title: String
    let count: Int

    var body: some View {
        HStack(spacing: Layout.rowInnerSpacing) {
            Text(verbatim: title)
                .font(Typography.sectionHeader)
                .foregroundStyle(Palette.secondaryLabel)
            Spacer(minLength: Layout.spacingMedium)
            Text(count, format: .number)
                .font(Typography.countCapsule)
                .monospacedDigit()
                .foregroundStyle(Palette.label)
                .padding(.horizontal, Layout.countCapsuleHorizontalPadding)
                .padding(.vertical, Layout.countCapsuleVerticalPadding)
                .background(Palette.countCapsule, in: Capsule())
        }
        .accessibilityElement(children: .combine)
    }
}

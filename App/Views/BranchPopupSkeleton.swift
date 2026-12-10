import SwiftUI

/// The list while git is slow (git spec §2): three rows of `Palette.branchSkeletonFill` bars. Decorative.
struct BranchPopupSkeleton: View {
    private static let rowCount = 3
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: 0) {
            ForEach(0 ..< Self.rowCount, id: \.self) { _ in
                row
            }
        }
        .padding(.vertical, scale.length(Layout.popupRowInset)) // The list's inset: its rows arrive where these sit.
        .accessibilityHidden(true)
    }

    private var row: some View {
        HStack(spacing: scale.length(Layout.branchPopupRowGap)) {
            RoundedRectangle(cornerRadius: Layout.Radius.row, style: .continuous)
                .fill(palette.branchSkeletonFill)
                .frame(width: scale.length(Layout.popupIconPlateSize), height: scale.length(Layout.popupIconPlateSize))
            VStack(alignment: .leading, spacing: scale.length(Layout.spacingXSmall)) {
                bar(width: Layout.branchSkeletonTitleWidth, height: Layout.branchSkeletonTitleHeight)
                bar(width: Layout.branchSkeletonDetailWidth, height: Layout.branchSkeletonDetailHeight)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .frame(height: scale.length(Layout.branchPopupRowHeight))
    }

    private func bar(width: ScalableLength, height: ScalableLength) -> some View {
        RoundedRectangle(cornerRadius: Layout.Radius.keyCap, style: .continuous)
            .fill(palette.branchSkeletonFill)
            .frame(width: scale.length(width), height: scale.length(height))
    }
}

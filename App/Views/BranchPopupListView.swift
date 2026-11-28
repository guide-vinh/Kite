import SwiftUI

/// The branch popup's list (git spec §2): the section header, the error row, the rows or the loading rows or the empty
/// block, the limit line, the create row with its validation line. During a merge or rebase the reason sits above the
/// rows (`BranchPopupBlockedNote`, UX2-43). The rows
/// scroll past `Layout.branchPopupVisibleRows`, or sooner when the parts beside them leave less of `room`.
struct BranchPopupListView: View {
    let viewModel: BranchPopupViewModel
    /// What the card leaves for this view (`PopupGeometry.room`).
    let room: CGFloat
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale
    @State private var fit = PopupCardFit()

    private var content: BranchPopupContent {
        viewModel.content
    }

    var body: some View {
        VStack(spacing: 0) {
            sectionHeader
            if let reason = viewModel.context?.blockedReason() {
                BranchPopupBlockedNote(text: reason) // UX2-43: above the rows it explains.
            }
            if case let .failed(error) = viewModel.loading {
                BranchPopupErrorRow(
                    message: GitStepFailure(error: error, step: .listing).message(locale: locale),
                    retry: { viewModel.load() }
                )
            }
            rows
            if content.isLimited {
                note(BranchPopupText.limitNote(
                    query: viewModel.query, shown: content.rows.count, matches: content.matchCount,
                    bundle: LocalizedBundle.bundle(for: locale), locale: locale
                ))
            }
            if let row = content.createRow {
                create(row)
            }
        }
        .popupHeightChange { fit.content = $0 }
    }

    private var listMaxHeight: CGFloat {
        let rows = scale.length(Layout.branchPopupRowHeight) * Layout.branchPopupVisibleRows
        return fit.listMaxHeight(room: room, budget: rows + 2 * scale.length(Layout.popupRowInset))
    }

    private var sectionHeader: some View {
        HStack {
            Text(viewModel.query.isEmpty ? "git.branch.section.local" : "git.branch.section.matching", tableName: "Git")
                .uiFont(Typography.branchPopupSection)
            Spacer(minLength: scale.length(Layout.spacingMedium))
            Text("git.branch.sortedBy", tableName: "Git")
                .uiFont(Typography.branchPopupSectionDetail)
        }
        .foregroundStyle(palette.secondaryLabel)
        .lineLimit(1)
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .frame(height: scale.length(Layout.branchPopupSectionHeight))
    }

    @ViewBuilder private var rows: some View {
        if viewModel.loading == .loading(showsSkeleton: true), content.rows.isEmpty {
            BranchPopupSkeleton()
        } else if content.rows.isEmpty, !viewModel.query.isEmpty, viewModel.loading == .idle {
            BranchPopupEmptyView(query: viewModel.query, source: content.emptySource)
        } else if !content.rows.isEmpty {
            list
        }
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(Array(content.rows.enumerated()), id: \.element.id) { index, row in
                        BranchPopupRowView(
                            row: row,
                            isSelected: index == viewModel.selectedIndex,
                            isBlocked: viewModel.context?.isBlocked == true
                        )
                        .id(row.id)
                        .onTapGesture {
                            viewModel.confirm(row)
                        }
                    }
                }
                .padding(.vertical, scale.length(Layout.popupRowInset)) // The selection plate's edge and shadow.
            }
            .frame(maxHeight: listMaxHeight)
            .fixedSize(horizontal: false, vertical: true)
            .popupHeightChange { fit.list = $0 }
            .popupSelectionScroll(following: viewModel.selectedIndex) { index in
                if content.rows.indices.contains(index) {
                    proxy.scrollTo(content.rows[index].id)
                }
            }
        }
    }

    private func create(_ row: BranchCreateRow) -> some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(palette.separator)
                .frame(height: Layout.hairlineWidth)
            BranchCreateRowView(row: row, isSelected: row.isEnabled && viewModel.selectedIndex == content.rows.count)
                .onTapGesture {
                    viewModel.createFromQuery()
                }
            if let problem = row.problem {
                BranchPopupProblemLine(
                    text: problem.message(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
                )
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(verbatim: text)
            .uiFont(Typography.branchValidation)
            .foregroundStyle(palette.secondaryLabel)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .padding(.vertical, scale.length(Layout.branchPopupNoteVerticalPadding))
    }
}

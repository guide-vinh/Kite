import SwiftUI

/// The branch popup's list (git spec §2): the section header, the error row, the rows or the loading rows or the empty
/// block, the limit line, the create row with its validation line, and the reason during a merge or rebase.
struct BranchPopupListView: View {
    let viewModel: BranchPopupViewModel
    let maxHeight: CGFloat
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    private var content: BranchPopupContent {
        viewModel.content
    }

    var body: some View {
        VStack(spacing: 0) {
            sectionHeader
            if case let .failed(message) = viewModel.loading {
                BranchPopupErrorRow(message: message, retry: { viewModel.load() })
            }
            rows
            if content.isLimited {
                note(BranchPopupText.limit(content.matchCount))
            }
            if let row = content.createRow {
                create(row)
            }
            if let reason = viewModel.context?.blockedReason() {
                note(reason) // A state, not a validation error.
            }
        }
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
            }
            .frame(maxHeight: maxHeight)
            .fixedSize(horizontal: false, vertical: true)
            .onChange(of: viewModel.selectedIndex) { _, index in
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
                BranchPopupProblemLine(text: problem.message())
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(verbatim: text)
            .uiFont(Typography.branchValidation)
            .foregroundStyle(palette.secondaryLabel)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, scale.length(Layout.popupRowContentInset))
            .padding(.vertical, scale.length(Layout.branchPopupNoteVerticalPadding))
    }
}

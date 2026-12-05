import SwiftUI

/// The terminal's notices, each with a divider under it: the fallback environment notice, New AI Session's notice and
/// the coordinator's hint. Drawn above the panel's header, or, while the terminals are editor tabs (the panel hidden,
/// ADR 2026-12-04 terminal-layout-mode), at the top of the focused editor pane whatever tab it shows (ADR 2026-12-05
/// terminal-notices-in-the-focused-pane), so no notice is lost with the panel.
struct TerminalNoticesView: View {
    let viewModel: TerminalTabsViewModel

    var body: some View {
        if viewModel.showsFallbackNotice {
            TerminalFallbackNoticeView {
                viewModel.dismissFallbackNotice()
            }
            Divider()
        }
        if let notice = viewModel.aiSessionNotice {
            TerminalAISessionNoticeView(notice: notice) {
                viewModel.dismissAISessionNotice()
            }
            Divider()
        }
        if viewModel.showsCoordinatorHint {
            TerminalCoordinatorHintView {
                viewModel.dismissCoordinatorHint()
            }
            Divider()
        }
    }
}

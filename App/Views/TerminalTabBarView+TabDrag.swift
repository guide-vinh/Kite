import SwiftUI

/// The terminal header's tab drags (DRAGTABS, ADR 2026-12-03-terminal-tabs-drag-between-strips): the header is a drop
/// zone of the panel's strip, and each pill a drag source of its terminal (not while it shows its rename field). No
/// dragging without `drag` (a strip shown on its own).
extension TerminalTabBarView {
    /// The header as the panel strip's drop zone, its line as tall as a pill.
    var dropZone: TabStripDropZone {
        TabStripDropZone(
            strip: .panel, handler: drag, order: viewModel.panelTabs.map(\.id),
            spacing: scale.length(Layout.terminalPillSpacing),
            leadingX: leadingInset + scale.length(Layout.terminalHeaderLeadingInset),
            lineHeight: scale.length(Layout.terminalPillHeight)
        )
    }

    /// `tab`'s pill as a drag source.
    func pillDrag(_ tab: TerminalTab) -> TabStripChipDrag {
        TabStripChipDrag(
            strip: .panel, id: tab.id, item: .panelTerminal(tab.id), handler: drag,
            isEnabled: viewModel.renamingTabID != tab.id
        )
    }
}

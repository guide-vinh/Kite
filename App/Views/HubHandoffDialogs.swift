import SwiftUI

/// A project window's Send to Coordinator… sheet (G9), shown only in the window of the tab's project. A view of its own
/// in the window's background, so it shares no view with another dialog. Esc, Cancel or the sheet going away writes
/// nothing (`HubHandoffViewModel.cancel()`).
struct HubHandoffDialogs: View {
    let handoff: HubHandoffViewModel
    let project: URL

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .sheet(item: sheetBinding) { draft in
                HubHandoffSheet(draft: draft, cancel: handoff.cancel) {
                    Task { await handoff.send() }
                }
                .interactiveDismissDisabled(draft.isSending)
            }
    }

    private var sheetBinding: Binding<HubHandoffDraft?> {
        Binding(
            get: {
                guard let draft = handoff.draft, draft.project == project else {
                    return nil
                }
                return draft
            },
            set: { newValue in
                if newValue == nil, handoff.draft?.project == project, handoff.draft?.isSending == false {
                    handoff.cancel()
                }
            }
        )
    }
}

import SwiftUI

/// A project window's trust sheet (GITTRUST): the first open question of `RepositoryTrustViewModel` whose action was
/// started from this window. A view of its own in the window's background, so it shares no presentation with other
/// dialogs. Only its buttons answer (Esc is Cancel): the sheet cannot be dismissed otherwise, so a dismissal can never
/// answer the next question by mistake.
struct RepositoryTrustDialog: View {
    let trust: RepositoryTrustViewModel
    let project: URL

    var body: some View {
        Color.clear
            .accessibilityHidden(true)
            .sheet(item: binding) { request in
                RepositoryTrustSheet(
                    request: request,
                    trust: { trust.trust(request) },
                    runWithoutHooks: { trust.runWithoutHooks(request) },
                    cancel: { trust.cancel(request) }
                )
                .interactiveDismissDisabled()
            }
    }

    private var binding: Binding<RepositoryTrustRequest?> {
        Binding(
            get: { trust.request(shownIn: project) },
            set: { _ in
                // Nothing: each button answers its own request, which removes it (see the type's comment).
            }
        )
    }
}

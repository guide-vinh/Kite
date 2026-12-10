import SwiftUI

/// The items of the sparkle's agent menu (step 50 A2), shared by the chevron's menu and the sparkle's context menu so
/// both are the same menu: Claude Code, Codex and Custom in that order, the one the sparkle starts checked, an agent
/// the login shell cannot run disabled with "not found", Custom without a command disabled with where to set it.
struct TerminalAgentMenuItems: View {
    let items: [AIAgentMenuItem]
    let onPick: (AIAgentChoice) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        ForEach(items) { item in
            // A checked item picked again still starts its agent: the binding's setter picks whatever it is given.
            Toggle(isOn: Binding(get: { item.isSparkleAgent }, set: { _ in onPick(item.agent) })) {
                Text(verbatim: item.title(bundle: bundle, locale: locale))
            }
            .disabled(!item.isEnabled)
        }
    }
}

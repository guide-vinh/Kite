import SwiftUI

/// Send to Coordinator… in a context menu (G9: the terminal tab's and the sessions board row's): the item, and while it
/// is disabled its short reason as a second, disabled line under it, so the reason is read without hovering, and the
/// full reason as the item's help.
struct HubHandoffMenuItems: View {
    let entry: HubHandoffMenuEntry
    @Environment(\.locale) private var locale

    var body: some View {
        Button {
            entry.action()
        } label: {
            Text(verbatim: HubHandoffText.menuItem(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
        }
        .disabled(!entry.isEnabled)
        .help(Text(verbatim: entry.reason ?? ""))
        if let line = entry.menuLine {
            Text(verbatim: line)
        }
    }
}

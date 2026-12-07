import SwiftUI

/// The menu bar panel's footer (step 51): New AI Session (in the front project; disabled with no project window, its
/// hint then on a second line under it, no tooltip) and Open Kite. Each item is a whole-width button with the hover
/// plate (`MenuBarItemButtonStyle`), and the panel's own focus ring when macOS keyboard navigation moves there.
struct MenuBarSessionsFooter: View {
    private enum Item: Hashable {
        case newSession
        case openApp
    }

    let canStartNewSession: Bool
    let appName: String
    let actions: MenuBarSessionsActions
    @FocusState private var focusedItem: Item?
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        let bundle = LocalizedBundle.bundle(for: locale)
        VStack(spacing: 0) {
            Button(action: actions.newSession) {
                item(
                    symbol: SymbolName.menuBarNewSession,
                    title: MenuBarSessionText.newSession(bundle: bundle, locale: locale),
                    hint: canStartNewSession ? nil : MenuBarSessionText.noProjectHint(bundle: bundle, locale: locale)
                )
            }
            .buttonStyle(MenuBarItemButtonStyle(isFocused: focusedItem == .newSession))
            .focused($focusedItem, equals: .newSession)
            .disabled(!canStartNewSession)
            Button(action: actions.openApp) {
                item(
                    symbol: SymbolName.menuBarOpenApp,
                    title: MenuBarSessionText.openApp(appName: appName, bundle: bundle, locale: locale),
                    hint: nil
                )
            }
            .buttonStyle(MenuBarItemButtonStyle(isFocused: focusedItem == .openApp))
            .focused($focusedItem, equals: .openApp)
        }
        .focusEffectDisabled()
        .padding(.vertical, scale.length(Layout.menuBarSectionInset))
    }

    private func item(symbol: String, title: String, hint: String?) -> some View {
        let isEnabled = hint == nil
        return HStack(alignment: .firstTextBaseline, spacing: scale.length(Layout.menuBarMarkGap)) {
            Image(systemName: symbol)
                .uiFont(Typography.menuBarFooterGlyph)
                .frame(width: scale.length(Layout.menuBarMarkColumnWidth))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: scale.length(Layout.menuBarRowLineGap)) {
                Text(verbatim: title)
                    .uiFont(Typography.menuBarFooterItem)
                if let hint {
                    Text(verbatim: hint)
                        .uiFont(Typography.menuBarNote)
                        .foregroundStyle(palette.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .foregroundStyle(isEnabled ? palette.label : palette.secondaryLabel)
        .padding(.horizontal, scale.length(Layout.popupRowContentInset))
        .padding(.vertical, scale.length(Layout.menuBarFooterItemVerticalPadding))
        .frame(minHeight: scale.length(Layout.menuBarFooterItemHeight))
    }
}

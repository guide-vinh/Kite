import AppKit
@testable import Kite
import SwiftUI
import Testing

/// "Sửa commit cuối" on the toggle and the button, measured in the real views (brief 29B r3 fix 1): the bar's narrowest
/// form puts each on its own row, and each must fit the column whole.
@MainActor
struct CommitVietnameseFitTests {
    private func width(of view: some View, _ text: UITextSize) -> CGFloat {
        let root = view.environment(\.uiScale, text.scale).environment(\.locale, Locale(identifier: "vi"))
        return NSHostingController(rootView: root).sizeThatFits(in: CGSize(width: 2000, height: 200)).width
    }

    private func toggle(_ isOn: Bool) -> AmendToggleView {
        AmendToggleView(isOn: isOn, isEnabled: true, toggle: {})
    }

    private func button(keyCap: Bool) -> CommitButtonView {
        CommitButtonView(isAmending: true, isCommitting: false, isEnabled: true, showsKeyCap: keyCap, commit: {})
    }

    @Test(arguments: [UITextSize.medium, .extraLarge], [Layout.sidebarDefaultWidth, Layout.sidebarMinWidth])
    func theToggleAndTheButtonFitTheColumnWhole(text: UITextSize, sidebar: Double) {
        let column = sidebar - 2 * text.scale.length(Layout.commitAreaHorizontalPadding)
        let toggle = width(of: toggle(true), text)
        let button = width(of: button(keyCap: false), text)
        #expect(toggle <= column, "toggle \(toggle) of \(column)")
        #expect(button <= column, "button \(button) of \(column)")
    }
}

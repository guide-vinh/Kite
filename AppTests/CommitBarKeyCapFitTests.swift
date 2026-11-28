import AppKit
@testable import Kite
import SwiftUI
import Testing

/// The ⌘↩ cap on the commit button at the snapshot suites' sidebar widths (GITPOLISH, VIPOLISH2): in Vietnamese the
/// button stacks under the toggle and keeps its cap, with Amend on and off; English stays on one row with its cap.
/// Mirrors the order of `CommitAreaView.bar`'s `ViewThatFits`: row with cap, stack with cap, row without cap, then
/// stack without cap.
@MainActor
struct CommitBarKeyCapFitTests {
    enum Form: Equatable {
        case rowWithCap, row, stackWithCap, stack
    }

    private let scale = UITextSize.medium.scale

    private func width(of view: some View, language: String) -> CGFloat {
        let root = view.environment(\.uiScale, scale).environment(\.locale, Locale(identifier: language))
        return NSHostingController(rootView: root).sizeThatFits(in: CGSize(width: 2000, height: 200)).width
    }

    private func button(keyCap: Bool, isAmending: Bool, language: String) -> CGFloat {
        let view = CommitButtonView(
            isAmending: isAmending, isCommitting: false, isEnabled: true, showsKeyCap: keyCap, commit: {}
        )
        return width(of: view, language: language)
    }

    private func form(language: String, isAmending: Bool, sidebar: Double) -> Form {
        let column = sidebar - 2 * scale.length(Layout.commitAreaHorizontalPadding)
        let spacing = scale.length(Layout.commitAreaSpacing)
        let toggle = width(of: AmendToggleView(isOn: isAmending, isEnabled: true, toggle: {}), language: language)
        let withCap = button(keyCap: true, isAmending: isAmending, language: language)
        let withoutCap = button(keyCap: false, isAmending: isAmending, language: language)
        if toggle + spacing + withCap <= column {
            return .rowWithCap
        }
        if withCap <= column {
            return .stackWithCap
        }
        return toggle + spacing + withoutCap <= column ? .row : .stack
    }

    @Test(arguments: [true, false], [Layout.sidebarDefaultWidth, Layout.sidebarMinWidth])
    func theStackedVietnameseButtonKeepsItsCap(isAmending: Bool, sidebar: Double) {
        #expect(form(language: "vi", isAmending: isAmending, sidebar: sidebar) == .stackWithCap)
    }

    @Test(arguments: [true, false], [Layout.sidebarDefaultWidth, Layout.sidebarMinWidth])
    func englishStaysOnOneRowWithItsCap(isAmending: Bool, sidebar: Double) {
        #expect(form(language: "en", isAmending: isAmending, sidebar: sidebar) == .rowWithCap)
    }
}

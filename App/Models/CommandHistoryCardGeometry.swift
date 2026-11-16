import CoreGraphics

/// Where the Command History card sits (UX2-06): on the terminal panel it belongs to, not centred over the editor.
/// Pure; every frame is measured from the window's top-leading corner.
///
/// - **Width:** Quick Open's width, capped to the panel less `edgeMargin` on each side (and to the window's).
/// - **Across:** centred on the panel, kept `edgeMargin` inside the window.
/// - **Down:** its top just under the panel's header (`headerHeight`), so the tab strip stays visible; when that
///   leaves the list less than `minimumListHeight` above the window's bottom margin (a short panel), the card moves up
///   until it does, but never above `fallbackTop` (Quick Open's top).
/// - **No panel** (the terminal hidden, or not measured yet): Quick Open's place, centred at `fallbackTop`.
///
/// `maxHeight` is the room left for the list (`PopupGeometry.room` under the card's top, less `fixedHeight` and
/// `noticeHeight`), so the card with its notice row ends inside the window at every text size and language (RV1 R1).
struct CommandHistoryCardGeometry: Sendable, Equatable {
    let window: CGSize
    let panel: CGRect?
    let preferredWidth: CGFloat
    let headerHeight: CGFloat
    /// The card's field and footer with their hairlines.
    let fixedHeight: CGFloat
    /// The notice row over the list (`CommandHistoryNoteRow`, as measured; it wraps), 0 when none shows.
    var noticeHeight: CGFloat = 0
    let minimumListHeight: CGFloat
    let fallbackTop: CGFloat
    let edgeMargin: CGFloat

    var placement: PopupCardPlacement {
        guard let panel, panel.width > 0, panel.height > 0 else {
            let width = max(0, min(preferredWidth, window.width - 2 * edgeMargin))
            return place(x: (window.width - width) / 2, top: fallbackTop, width: width)
        }
        let width = max(0, min(preferredWidth, panel.width - 2 * edgeMargin, window.width - 2 * edgeMargin))
        let x = min(max(panel.midX - width / 2, edgeMargin), max(edgeMargin, window.width - edgeMargin - width))
        let lowestTop = window.height - Layout.findPopupVerticalWindowMargin - aroundList - minimumListHeight
        let top = max(fallbackTop, min(panel.minY + headerHeight, lowestTop))
        return place(x: x, top: top, width: width)
    }

    private func place(x: CGFloat, top: CGFloat, width: CGFloat) -> PopupCardPlacement {
        PopupCardPlacement(
            origin: CGPoint(x: x, y: top),
            width: width,
            maxHeight: PopupGeometry.room(contentHeight: window.height, top: top, fixedHeight: aroundList)
        )
    }

    /// Everything of the card but its list: the field, the footer and the notice row.
    private var aroundList: CGFloat {
        fixedHeight + noticeHeight
    }
}

import CoreGraphics

extension LayoutChecks {
    /// The elements a person can see: every element not under a scrolling ancestor, and those under one whose frame
    /// reaches at least `LayoutAuditLimits.minimumVisibleExtent` into what their scroll views show
    /// (`LayoutElement.visibleRect`). The others are rows scrolled away or lazy rows SwiftUI keeps unplaced (a lazy
    /// list puts every row it has not laid out at one place below its content: RV1-P4 pattern 2); no check judges
    /// them. `LayoutAudit` filters with it before every check.
    static func onScreen(_ elements: [LayoutElement]) -> [LayoutElement] {
        elements.filter { element in
            guard let visible = element.visibleRect else {
                return true
            }
            let shown = element.frame.intersection(visible)
            let minimum = LayoutAuditLimits.minimumVisibleExtent
            return !shown.isNull && shown.width >= minimum && shown.height >= minimum
        }
    }

    /// The part of `element`'s frame on screen: its frame inside what its scroll views show.
    static func shownFrame(of element: LayoutElement) -> CGRect {
        element.visibleRect.map { element.frame.intersection($0) } ?? element.frame
    }
}

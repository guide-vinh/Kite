import Foundation

/// The reasons of the RV1-P4 triage entries (`rv1Triage*`), one per decision: an accepted finding says why it is
/// not a defect a person sees; a real defect says what the fix Peer fixes (`LayoutAuditException.realDefect`).
extension LayoutAuditException {
    enum RV1Reason {
        /// R1 (real).
        static let r1 = """
        Command History card footer below the window at Vietnamese Extra Large with a notice row
        """
        /// A1 (accepted).
        static let a1 = """
        Floating Glass rows sheet: the expanded rail row is 96 pt wide by design and tail-truncates a long \
        branch line with an ellipsis; the rail popover shows the branch and the change count in full
        """
        /// A2 (accepted).
        static let a2 = """
        Branch switch failure card: git's long message sits in a scroll view (scrolls by design); the audit \
        sees only the visible part of the text's frame
        """
        /// A3 (accepted).
        static let a3 = """
        Welcome recent-project row for a missing folder: one combined accessibility element (avatar, name, \
        status); the sampler reads the faded avatar tile as the text. Measured in the renders: name #525F75 \
        6.3:1 and status #964F1E 6.0:1 on #FBFDFF (light), #A3B1C6 7.5:1 and #F6C779 10.3:1 on #1A212B \
        (dark)
        """
        /// A3 (accepted).
        static let a3Vietnamese = """
        Welcome recent-project row for a missing folder (Vietnamese): one combined accessibility element; \
        the sampler reads the faded avatar tile as the text; name and status measure 6.0:1 or more in the \
        renders
        """
        /// A4 (accepted).
        static let a4 = """
        Find in Files preview: one accessibility element holds every preview line; its ink is spread over \
        the syntax colours, none reaching the sampler's 2 % share, so the match token's highlight box is \
        read as the text. The code reads dark on the card in the render (k-fif-popup-min crop)
        """
    }
}

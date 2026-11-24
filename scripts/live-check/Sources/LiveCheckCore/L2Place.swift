import CoreGraphics
import Foundation

/// Where the "New output" pill sits (FR-TERM-87: bottom centre of the terminal), judged on AX frames in global
/// top-left coordinates (a larger y is lower on screen).
public enum L2Place {
    /// The pill lies inside the terminal, in its lower half, and its centre is the terminal's horizontal centre
    /// within `Limits.l2CentreTolerance`.
    public static func isBottomCentre(_ pill: CGRect?, in terminal: CGRect?) -> Bool {
        guard let pill, let terminal, !pill.isEmpty else { return false }
        let inside = terminal.insetBy(dx: -Limits.l2CentreTolerance, dy: -Limits.l2CentreTolerance).contains(pill)
        let centred = abs(pill.midX - terminal.midX) <= Limits.l2CentreTolerance
        return inside && centred && pill.midY > terminal.midY
    }
}

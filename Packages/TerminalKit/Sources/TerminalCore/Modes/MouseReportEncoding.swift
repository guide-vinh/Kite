import Foundation

/// How mouse reports are encoded (xterm `ctlseqs` "Extended coordinates"), TE-SEQ-15.
public enum MouseReportEncoding: Sendable, Equatable {
    /// `CSI M Cb Cx Cy`, coordinates as single bytes.
    case legacy
    /// DEC private mode 1006: `CSI < Cb ; Cx ; Cy M/m`.
    case sgr
}

import Darwin

/// A terminal window size in cells and pixels, applied to the PTY with `TIOCSWINSZ` (TE-PTY-06).
///
/// Setting it on the master before the spawn gives the child its first size; changing it later makes the kernel send
/// `SIGWINCH` to the terminal's foreground process group.
struct PTYWindowSize: Equatable, Sendable {
    var rows: UInt16
    var columns: UInt16
    var pixelWidth: UInt16
    var pixelHeight: UInt16

    init(rows: UInt16, columns: UInt16, pixelWidth: UInt16 = 0, pixelHeight: UInt16 = 0) {
        self.rows = rows
        self.columns = columns
        self.pixelWidth = pixelWidth
        self.pixelHeight = pixelHeight
    }

    /// Sends this size to the terminal behind `descriptor` (normally the master).
    func apply(to descriptor: Int32) throws(PTYError) {
        var size = winsize(ws_row: rows, ws_col: columns, ws_xpixel: pixelWidth, ws_ypixel: pixelHeight)
        guard ioctl(descriptor, TIOCSWINSZ, &size) == 0 else {
            throw .callFailed(call: "ioctl(TIOCSWINSZ)", code: errno)
        }
    }
}

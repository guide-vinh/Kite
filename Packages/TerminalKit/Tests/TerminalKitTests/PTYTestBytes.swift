/// Control bytes the PTY tests type into the master.
enum PTYTestBytes {
    /// ETX (Ctrl-C): with `ISIG`, the line discipline turns it into SIGINT for the foreground process group.
    static let controlC: UInt8 = 0x03
    /// Carriage return, what the Return key sends.
    static let returnKey = "\r"
}

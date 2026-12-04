import Darwin
import PTYSpawnSupport

/// The terminal settings (termios) Kite gives a new PTY before the child starts (TE-PTY-05).
///
/// The values are the system's own defaults from `<sys/ttydefaults.h>`, filled in by `kite_pty_default_termios`
/// (target `PTYSpawnSupport`), plus `IUTF8`: canonical mode with echo, `VERASE` = DEL, the standard control
/// characters, `ONLCR`, `CS8`. No control byte is typed by hand here.
enum PTYTerminalSettings {
    /// Applies the defaults to the terminal behind `descriptor` (the slave, before the spawn) with `TCSANOW`.
    static func applyDefaults(to descriptor: Int32) throws(PTYError) {
        var settings = termios()
        kite_pty_default_termios(&settings)
        guard tcsetattr(descriptor, TCSANOW, &settings) == 0 else {
            throw .callFailed(call: "tcsetattr", code: errno)
        }
    }

    /// Turns on `IUTF8` for a terminal whose slave Kite did not prepare (`descriptor` is the master): a library's `forkpty` spawns
    /// through `forkpty` with no settings, so its PTY starts without the flag and a cooked-mode erase removes one byte
    /// of a multi-byte letter.
    static func enableUTF8Erase(on descriptor: Int32) throws(PTYError) {
        var settings = termios()
        guard tcgetattr(descriptor, &settings) == 0 else {
            throw .callFailed(call: "tcgetattr", code: errno)
        }
        settings.c_iflag |= tcflag_t(IUTF8)
        guard tcsetattr(descriptor, TCSANOW, &settings) == 0 else {
            throw .callFailed(call: "tcsetattr", code: errno)
        }
    }
}

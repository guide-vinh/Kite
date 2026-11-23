import Darwin

/// Whether a PTY's line discipline is at a secret prompt (KX-SKE, FR-TERM-88): echo off in canonical mode, as
/// `readpassphrase(3)` sets it for ssh, sudo or `read -s`. A line editor (zsh's ZLE) or a full-screen program turns
/// canonical mode off as well, so neither counts.
enum PTYSecretPrompt {
    /// `ECHO` clear and `ICANON` set in the termios local flags.
    static func isSecretPrompt(localFlags: tcflag_t) -> Bool {
        localFlags & tcflag_t(ECHO) == 0 && localFlags & tcflag_t(ICANON) != 0
    }

    /// Reads the termios of `descriptor`, a PTY master (on macOS the master reads the terminal's shared settings);
    /// `false` when they cannot be read. One `tcgetattr` call, which never blocks.
    static func read(descriptor: Int32) -> Bool {
        var settings = termios()
        guard tcgetattr(descriptor, &settings) == 0 else {
            return false
        }
        return isSecretPrompt(localFlags: settings.c_lflag)
    }
}

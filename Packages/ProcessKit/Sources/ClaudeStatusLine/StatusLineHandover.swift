import Darwin
import Foundation

/// Runs the user's command in place of the recorder's process: the same pid, environment, folder, output and error, and
/// `input` again on standard input.
///
/// The input goes into a socket pair whose buffer is made big enough first, so it is all there before the command
/// starts and no second process has to feed it.
enum StatusLineHandover {
    /// CoreFoundation sets this variable in every process that loads it, the recorder too; the user's command gets the
    /// value the shell had.
    static let textEncodingVariable = "__CF_USER_TEXT_ENCODING"
    private static let fallbackShell = "/bin/sh"
    private static let shellNames: Set<String> = ["sh", "bash", "zsh", "dash", "ksh"]
    private static let absolutePathPrefix = "/"
    private static let commandOption = "-c"
    /// Room for the kernel's own bookkeeping beside the bytes.
    private static let bufferSlack = 16 * 1024

    /// Returns only when the command could not be started. `textEncoding`: the variable's value before the recorder
    /// started; empty when it was not set.
    static func run(_ command: String, shell: String, textEncoding: String, input: Data) {
        guard offerOnStandardInput(input) else {
            return
        }
        if textEncoding.isEmpty {
            unsetenv(textEncodingVariable)
        } else {
            setenv(textEncodingVariable, textEncoding, 1)
        }
        let shell = isShell(shell) ? shell : fallbackShell
        var arguments: [UnsafeMutablePointer<CChar>?] = [shell, commandOption, command].map { strdup($0) } + [nil]
        execv(shell, &arguments)
    }

    /// The shell that ran Kite's text (`$0`), when it is one by an absolute path.
    static func isShell(_ path: String) -> Bool {
        path.hasPrefix(absolutePathPrefix) && shellNames.contains(URL(filePath: path).lastPathComponent)
            && access(path, X_OK) == 0
    }

    private static func offerOnStandardInput(_ input: Data) -> Bool {
        var ends: [Int32] = [-1, -1]
        guard socketpair(AF_UNIX, SOCK_STREAM, 0, &ends) == 0 else {
            return false
        }
        var size = Int32(clamping: input.count + bufferSlack)
        let length = socklen_t(MemoryLayout<Int32>.size)
        setsockopt(ends[0], SOL_SOCKET, SO_RCVBUF, &size, length)
        setsockopt(ends[1], SOL_SOCKET, SO_SNDBUF, &size, length)
        // Never waits: nobody reads the other end yet.
        _ = fcntl(ends[1], F_SETFL, O_NONBLOCK)
        let isWritten = input.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                let count = write(ends[1], bytes.baseAddress?.advanced(by: offset), bytes.count - offset)
                guard count > 0 else {
                    return false
                }
                offset += count
            }
            return true
        }
        close(ends[1])
        let isInPlace = isWritten && dup2(ends[0], STDIN_FILENO) == STDIN_FILENO
        close(ends[0])
        return isInPlace
    }
}

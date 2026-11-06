#if KITE_TERMINAL_RECORDER
    import Darwin
    import Foundation

    /// Validates the recordings folder named by the configuration. Compiled only into the recorder build.
    ///
    /// The folder must be set, non-empty, an existing directory itself (a symbolic link is refused, `lstat`) and owned
    /// by the configured user. Nothing is created: the Makefile creates the folder.
    enum TerminalRecorderDirectory {
        static func resolve(_ configuration: TerminalRecorderConfiguration) throws(TerminalRecorderError) -> URL {
            guard let value = configuration.directoryValue, !value.isEmpty else {
                throw .directoryUnset
            }
            var info = stat()
            guard lstat(value, &info) == 0, info.st_mode & S_IFMT == S_IFDIR else {
                throw .notADirectory
            }
            guard info.st_uid == configuration.ownerID else {
                throw .notOwnedByUser
            }
            return URL(filePath: value, directoryHint: .isDirectory)
        }
    }
#endif

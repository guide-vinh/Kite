#if KITE_TERMINAL_RECORDER
    import Darwin
    import Foundation
    @testable import TerminalKit
    import Testing

    /// A recordings folder inside a test's temp directory, the recorder configuration that points at it, and
    /// timing-free waits for the recorder's file (polling with the PTY tests' deadline).
    struct TerminalRecorderTestFolder {
        private static let fileExtension = "termrec"
        private static let endLine = "\nend\n"

        let url: URL

        /// `recordings` inside `parent`, created.
        init(in parent: URL) throws {
            url = parent.appending(path: "recordings", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        }

        /// The configuration that makes `PseudoTerminal.start` record into this folder.
        func configuration(maxRecordingBytes: Int = TerminalRecorderLimits.maxRecordingBytes)
            -> TerminalRecorderConfiguration
        {
            Self.configuration(directory: url.path(percentEncoded: false), maxRecordingBytes: maxRecordingBytes)
        }

        static func configuration(
            directory: String,
            maxRecordingBytes: Int = TerminalRecorderLimits.maxRecordingBytes
        ) -> TerminalRecorderConfiguration {
            TerminalRecorderConfiguration(
                environment: [TerminalRecorderConfiguration.directoryVariable: directory],
                maxRecordingBytes: maxRecordingBytes
            )
        }

        /// Every `.termrec` file in the folder.
        func recordings() throws -> [URL] {
            try FileManager.default.contentsOfDirectory(at: url, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension == Self.fileExtension }
        }

        /// The single recording once its `end` line is written; `nil` when that does not happen before the deadline.
        func waitForFinishedRecording() async throws -> URL? {
            let clock = ContinuousClock()
            let deadline = clock.now + PTYTestTiming.processTimeout
            while clock.now < deadline {
                let files = try recordings()
                if files.count == 1, try String(contentsOf: files[0], encoding: .utf8).hasSuffix(Self.endLine) {
                    return files[0]
                }
                try await Task.sleep(for: PTYTestTiming.pollInterval)
            }
            return nil
        }

        /// The permission bits of `file` (`lstat`).
        static func permissions(of file: URL) -> mode_t? {
            var info = stat()
            guard lstat(file.path(percentEncoded: false), &info) == 0 else {
                return nil
            }
            return info.st_mode & ~S_IFMT
        }
    }
#endif

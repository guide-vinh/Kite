#if KITE_TERMINAL_RECORDER
    import Darwin
    import Foundation
    import os
    @testable import TerminalKit
    import Testing

    /// A recordings folder inside a test's temp directory, the recorder configuration that points at it, and a wait
    /// for the recorder's file that is woken by the recorder's own completion hook (`onFinished`), not by a clock.
    struct TerminalRecorderTestFolder {
        private static let fileExtension = "termrec"

        let url: URL
        /// Names reported by `onFinished`, in order.
        private let finishedNames = OSAllocatedUnfairLock<[String]>(initialState: [])
        private let finished = EventSignal()

        /// `recordings` inside `parent`, created.
        init(in parent: URL) throws {
            url = parent.appending(path: "recordings", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        }

        /// The configuration that makes `PseudoTerminal.start` record into this folder and report the closed file.
        func configuration(maxRecordingBytes: Int = TerminalRecorderLimits.maxRecordingBytes)
            -> TerminalRecorderConfiguration
        {
            var configuration = Self.configuration(
                directory: url.path(percentEncoded: false), maxRecordingBytes: maxRecordingBytes
            )
            configuration.onFinished = { [finishedNames, finished] name in
                finishedNames.withLock { $0.append(name) }
                finished.fire()
            }
            return configuration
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

        /// The recording once the recorder reported it closed (`onFinished`); `nil` only when the task is cancelled
        /// (the suite's hang guard). Also checks that exactly one file was reported and is in the folder.
        func finishedRecording() async throws -> URL? {
            guard await finished.wait(until: { !finishedNames.withLock(\.isEmpty) }) else {
                return nil
            }
            let names = finishedNames.withLock { $0 }
            #expect(names.count == 1)
            let files = try recordings()
            #expect(files.map(\.lastPathComponent) == names)
            return files.first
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

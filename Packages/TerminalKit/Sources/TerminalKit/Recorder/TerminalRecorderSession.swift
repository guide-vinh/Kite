#if KITE_TERMINAL_RECORDER
    import CoreKit
    import Darwin
    import Dispatch
    import Foundation
    import os

    /// Records one `PseudoTerminal` session as a `.termrec` version 2 file (brief T16 A3). Compiled only into the
    /// recorder build (`-DKITE_TERMINAL_RECORDER`); the normal app contains none of it.
    ///
    /// - Call sites (reader thread, main thread) only take the time and copy the bytes; every encode and write runs on
    ///   one serial queue, in call order. The queue starts inactive: its first block creates the file, which needs the
    ///   shell's PID (`attach(pid:)`); output read before that waits in the queue.
    /// - The file is closed exactly once: by `finish()` (exit, terminate, deinit), at the size cap, or on a write
    ///   error.
    /// - Logs only the file name (private), counts and `errno`; never bytes, text, paths or environment values.
    final class TerminalRecorderSession: Sendable {
        private static let queueLabel = "kite.terminal.recorder"

        private struct WriterState {
            var file: TerminalRecorderFile?
            var name: String?
            var bytesWritten = 0
            var eventCount = 0
            var finished = false
        }

        private struct StartState {
            var pid: pid_t?
            var activated = false
        }

        private let directory: URL
        private let size: PTYWindowSize
        private let date = Date()
        private let clock = TerminalRecorderClock()
        private let maxRecordingBytes: Int
        private let logger: Logger
        private let onFinished: (@Sendable (String) -> Void)?
        private let queue: DispatchQueue
        private let startState = OSAllocatedUnfairLock(initialState: StartState())
        /// Taken while reading the time and enqueueing, so file order = call order and times never decrease.
        private let ordering = OSAllocatedUnfairLock()
        private let writer = OSAllocatedUnfairLock(initialState: WriterState())

        /// A session for the current configuration, or `nil` (one error logged, without the path) when the folder is
        /// unusable.
        static func make(windowSize: PTYWindowSize, logger: Logger) -> TerminalRecorderSession? {
            let configuration = TerminalRecorderConfiguration.current
            do {
                let directory = try TerminalRecorderDirectory.resolve(configuration)
                return TerminalRecorderSession(
                    directory: directory, size: windowSize, configuration: configuration, logger: logger
                )
            } catch {
                logger.error("Terminal recording disabled: \(error.description, privacy: .public)")
                return nil
            }
        }

        private init(
            directory: URL, size: PTYWindowSize, configuration: TerminalRecorderConfiguration, logger: Logger
        ) {
            self.directory = directory
            self.size = size
            maxRecordingBytes = configuration.maxRecordingBytes
            onFinished = configuration.onFinished
            self.logger = logger
            queue = DispatchQueue(label: Self.queueLabel, qos: .utility, attributes: .initiallyInactive)
            queue.async { [self] in
                openFile()
            }
        }

        /// `onOutput` with every chunk copied to the recording first; the callback still gets the same buffer,
        /// synchronously.
        func recording(
            output onOutput: @escaping @Sendable (UnsafeRawBufferPointer) -> Void
        ) -> @Sendable (UnsafeRawBufferPointer) -> Void {
            { [self] buffer in
                record(output: Array(buffer))
                onOutput(buffer)
            }
        }

        /// `onExit` that ends the recording first.
        func finishing(
            onExit: @escaping @Sendable (TerminalExitStatus) -> Void
        ) -> @Sendable (TerminalExitStatus) -> Void {
            { [self] status in
                finish()
                onExit(status)
            }
        }

        /// The spawn succeeded: the file is created for `pid` and the queued events are written.
        func attach(pid: pid_t) {
            activate(pid: pid)
        }

        /// The spawn failed: no file is created.
        func cancel() {
            activate(pid: nil)
        }

        func record(output bytes: [UInt8]) {
            guard !bytes.isEmpty else {
                return
            }
            enqueue { TerminalRecorderLines.output(milliseconds: $0, bytes: bytes) }
        }

        func record(input bytes: [UInt8]) {
            guard !bytes.isEmpty else {
                return
            }
            enqueue { TerminalRecorderLines.input(milliseconds: $0, bytes: bytes) }
        }

        func record(resize newSize: PTYWindowSize) {
            enqueue { TerminalRecorderLines.resize(milliseconds: $0, size: newSize) }
        }

        /// Writes `end` and closes the file; later calls and later events do nothing.
        func finish() {
            ordering.withLock {
                queue.async { [self] in
                    close(reason: "Terminal recording stopped")
                }
            }
        }

        private func activate(pid: pid_t?) {
            let first = startState.withLock { state in
                guard !state.activated else {
                    return false
                }
                state.activated = true
                state.pid = pid
                return true
            }
            if first {
                queue.activate()
            }
        }

        /// Takes the time now and appends the line built from it on the queue. (Output and input without bytes never
        /// get here: the format requires at least one byte per such event.)
        private func enqueue(_ line: @escaping @Sendable (Int) -> [UInt8]) {
            ordering.withLock {
                let milliseconds = clock.milliseconds()
                queue.async { [self] in
                    append(line(milliseconds), isEvent: true)
                }
            }
        }

        // MARK: - On the queue

        private func openFile() {
            guard let pid = startState.withLock({ $0.pid }) else {
                writer.withLock { $0.finished = true }
                return
            }
            let name = TerminalRecorderFile.name(for: date, pid: pid)
            do {
                let file = try TerminalRecorderFile.create(named: name, in: directory)
                writer.withLock { state in
                    state.file = file
                    state.name = name
                }
                logger.info("Terminal recording started: \(name, privacy: .private)")
                append(TerminalRecorderLines.header(size: size, date: date, bundle: .main), isEvent: false)
            } catch {
                writer.withLock { $0.finished = true }
                logger.error("Terminal recording not started: \(error.description, privacy: .public)")
            }
        }

        private func append(_ line: [UInt8], isEvent: Bool) {
            guard let file = writer.withLock({ $0.finished ? nil : $0.file }) else {
                return
            }
            let used = writer.withLock { $0.bytesWritten }
            guard used + line.count + TerminalRecorderLines.end.count <= maxRecordingBytes else {
                close(reason: "Terminal recording stopped at the size cap")
                return
            }
            do {
                try file.append(line)
                writer.withLock { state in
                    state.bytesWritten += line.count
                    state.eventCount += isEvent ? 1 : 0
                }
            } catch {
                logger.error("Terminal recording write failed: \(error.description, privacy: .public)")
                closeFile(file, writeEnd: false)
            }
        }

        private func close(reason: String) {
            guard let file = writer.withLock({ $0.finished ? nil : $0.file }) else {
                writer.withLock { $0.finished = true }
                return
            }
            closeFile(file, writeEnd: true)
            let counts = writer.withLock { ($0.eventCount, $0.bytesWritten) }
            logger
                .info(
                    "\(reason, privacy: .public): \(counts.0, privacy: .public) events, \(counts.1, privacy: .public) bytes"
                )
        }

        private func closeFile(_ file: TerminalRecorderFile, writeEnd: Bool) {
            writer.withLock { $0.finished = true }
            do {
                if writeEnd {
                    try file.append(TerminalRecorderLines.end)
                    writer.withLock { $0.bytesWritten += TerminalRecorderLines.end.count }
                }
            } catch {
                logger.error("Terminal recording end failed: \(error.description, privacy: .public)")
            }
            if let code = file.close() {
                logger.error("Terminal recording close failed with errno \(code, privacy: .public)")
            }
            if let onFinished, let name = writer.withLock({ $0.name }) {
                onFinished(name)
            }
        }
    }
#endif

#if KITE_LOCAL_RECORDINGS
    import Foundation

    /// `make scrub-claude` (brief T16 B4): every `raw/*.termrec` is decoded, scrubbed, re-validated and verified
    /// (`LiveRecordingScrubber`), then written to `scrubbed/` under the same name (0600). The first failure stops the
    /// run and names the file only; nothing is written for that file.
    enum LocalClaudeScrubPipeline {
        /// The console line of one scrubbed file: its name and counts.
        struct Summary: Equatable {
            var file: String
            var outputEvents: Int
            var inputEvents: Int
            var resizes: Int

            var line: String {
                "LocalClaude scrub: \(file): \(outputEvents) output events, \(inputEvents) input events, "
                    + "\(resizes) resizes; scrubbed, structure unchanged, verified"
            }
        }

        static func run(folder: LocalClaudeFolder, secrets: [String]) throws -> [Summary] {
            let scrubber = LiveRecordingScrubber(secrets: secrets)
            let files = try LocalClaudeFolder.recordings(in: folder.raw, name: LocalClaudeFolder.rawName)
            try LocalClaudeFiles.ensureFolder(folder.scrubbed)
            return try files.map { file in
                let name = file.lastPathComponent
                let recording = try decode(file)
                let scrubbed: TermRecording
                let text: String
                do {
                    scrubbed = try scrubber.scrub(recording)
                    text = try TermRecordingEncoder.encode(scrubbed)
                } catch let error as LiveScrubError {
                    throw LocalClaudeError.scrubFailed(file: name, error)
                } catch let error as TermRecordingError {
                    throw LocalClaudeError.undecodable(file: name, error)
                }
                try LocalClaudeFiles.write(text, to: folder.scrubbed.appending(path: name))
                return summary(of: scrubbed, file: name)
            }
        }

        /// Reads and decodes one `.termrec` file.
        static func decode(_ file: URL) throws -> TermRecording {
            do {
                return try TermRecordingDecoder.decode(LocalClaudeFiles.read(file))
            } catch let error as TermRecordingError {
                throw LocalClaudeError.undecodable(file: file.lastPathComponent, error)
            }
        }

        private static func summary(of recording: TermRecording, file: String) -> Summary {
            var summary = Summary(file: file, outputEvents: 0, inputEvents: 0, resizes: 0)
            for event in recording.events {
                switch event {
                case .output: summary.outputEvents += 1
                case .input: summary.inputEvents += 1
                case .resize: summary.resizes += 1
                }
            }
            return summary
        }
    }
#endif

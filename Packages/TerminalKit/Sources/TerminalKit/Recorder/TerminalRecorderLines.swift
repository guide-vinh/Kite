#if KITE_TERMINAL_RECORDER
    import Foundation

    /// The text lines of a `.termrec` version 2 file, as the live recorder writes them (format: the test target's
    /// `TermRecording`). Compiled only into the recorder build.
    enum TerminalRecorderLines {
        static let program = "kite-session"
        private static let magic = "KITE-TERMREC"
        private static let formatVersion = 2
        private static let newline = "\n"
        private static let unknownValue = "unknown"
        private static let versionKey = "CFBundleShortVersionString"
        private static let buildKey = "CFBundleVersion"

        /// The header through the `events` line. `version` is the app's bundle id and version (no user data).
        static func header(size: PTYWindowSize, date: Date, bundle: Bundle) -> [UInt8] {
            let lines = [
                "\(magic) \(formatVersion)",
                "program \(program)",
                "version \(appVersion(of: bundle))",
                "size \(sizeText(size))",
                "recorded \(TerminalRecorderClock.dayUTC(date))",
                "events",
            ]
            return Array((lines.joined(separator: newline) + newline).utf8)
        }

        static func output(milliseconds: Int, bytes: [UInt8]) -> [UInt8] {
            Array("o \(milliseconds) \(Data(bytes).base64EncodedString())\(newline)".utf8)
        }

        static func input(milliseconds: Int, bytes: [UInt8]) -> [UInt8] {
            Array("i \(milliseconds) \(Data(bytes).base64EncodedString())\(newline)".utf8)
        }

        static func resize(milliseconds: Int, size: PTYWindowSize) -> [UInt8] {
            Array("r \(milliseconds) \(sizeText(size))\(newline)".utf8)
        }

        static let end = Array("end\(newline)".utf8)

        private static func sizeText(_ size: PTYWindowSize) -> String {
            "\(size.rows)x\(size.columns)"
        }

        /// `<bundle id> <short version> (<build>)`, without line breaks.
        private static func appVersion(of bundle: Bundle) -> String {
            let identifier = bundle.bundleIdentifier ?? unknownValue
            let version = bundle.object(forInfoDictionaryKey: versionKey) as? String ?? unknownValue
            let build = bundle.object(forInfoDictionaryKey: buildKey) as? String ?? unknownValue
            let text = "\(identifier) \(version) (\(build))"
            return String(text.filter { !$0.isNewline })
        }
    }
#endif

#if KITE_TERMINAL_RECORDER
    import Darwin
    import Dispatch
    import Foundation

    /// Times of the recorder: a monotonic origin for event times and the UTC calendar forms of the file name and the
    /// `recorded` header. Compiled only into the recorder build.
    struct TerminalRecorderClock: Sendable {
        private static let yearOffset = 1900
        private static let monthOffset = 1
        private static let yearDigits = 4
        private static let fieldDigits = 2

        private let originNanoseconds: UInt64

        /// Starts the event clock now (just before the spawn).
        init() {
            originNanoseconds = DispatchTime.now().uptimeNanoseconds
        }

        /// Monotonic milliseconds since the origin.
        func milliseconds() -> Int {
            let now = DispatchTime.now().uptimeNanoseconds
            return Int((now &- originNanoseconds) / TerminalRecorderLimits.nanosecondsPerMillisecond)
        }

        /// `yyyyMMdd-HHmmss` in UTC.
        static func compactUTC(_ date: Date) -> String {
            let time = utc(date)
            return pad(time.year, yearDigits) + pad(time.month, fieldDigits) + pad(time.day, fieldDigits) + "-"
                + pad(time.hour, fieldDigits) + pad(time.minute, fieldDigits) + pad(time.second, fieldDigits)
        }

        /// `yyyy-MM-dd` in UTC (the `.termrec` `recorded` header).
        static func dayUTC(_ date: Date) -> String {
            let time = utc(date)
            return pad(time.year, yearDigits) + "-" + pad(time.month, fieldDigits) + "-" + pad(time.day, fieldDigits)
        }

        private static func utc(_ date: Date)
            -> (year: Int, month: Int, day: Int, hour: Int, minute: Int, second: Int)
        {
            var seconds = time_t(date.timeIntervalSince1970.rounded(.down))
            var parts = tm()
            gmtime_r(&seconds, &parts)
            return (
                Int(parts.tm_year) + yearOffset, Int(parts.tm_mon) + monthOffset, Int(parts.tm_mday),
                Int(parts.tm_hour), Int(parts.tm_min), Int(parts.tm_sec)
            )
        }

        private static func pad(_ value: Int, _ width: Int) -> String {
            let text = String(value)
            return String(repeating: "0", count: max(0, width - text.count)) + text
        }
    }
#endif

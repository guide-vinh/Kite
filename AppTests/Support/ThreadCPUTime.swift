import Darwin

/// The CPU time (user + system) the calling thread has used so far, in milliseconds (`thread_info`), or nil when the
/// kernel does not answer. Read on the main thread by `FrameTimeRecorder` (brief KX-06): the difference between two
/// refreshes is all the main-thread work of one refresh, including drawing AppKit defers to the run loop.
enum ThreadCPUTime {
    private static let millisecondsPerSecond = 1000.0
    private static let millisecondsPerMicrosecond = 0.001

    static func currentMilliseconds() -> Double? {
        var info = thread_basic_info()
        var count = mach_msg_type_number_t(MemoryLayout<thread_basic_info>.size / MemoryLayout<integer_t>.size)
        let port = mach_thread_self()
        defer { mach_port_deallocate(mach_task_self_, port) }
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                thread_info(port, thread_flavor_t(THREAD_BASIC_INFO), $0, &count)
            }
        }
        guard result == KERN_SUCCESS else {
            return nil
        }
        return milliseconds(info.user_time) + milliseconds(info.system_time)
    }

    private static func milliseconds(_ value: time_value_t) -> Double {
        Double(value.seconds) * millisecondsPerSecond + Double(value.microseconds) * millisecondsPerMicrosecond
    }
}

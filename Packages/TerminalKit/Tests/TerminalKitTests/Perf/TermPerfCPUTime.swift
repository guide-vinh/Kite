import Darwin

/// CPU time used so far (user + system), for the idle measurement (brief T17 M8, TE-PERF-05).
enum TermPerfCPUTime {
    private static let microsecondsPerSecond = 1e6
    private static let nanosecondsPerSecond = 1e9

    /// This process, every thread (`getrusage(RUSAGE_SELF)`); nil when the call fails.
    static func processSeconds() -> Double? {
        var usage = rusage()
        guard getrusage(RUSAGE_SELF, &usage) == 0 else {
            return nil
        }
        return seconds(usage.ru_utime) + seconds(usage.ru_stime)
    }

    /// Another process (`proc_pid_rusage`, whose times are Mach absolute time units); nil when it cannot be read.
    static func processSeconds(pid: pid_t) -> Double? {
        var info = rusage_info_v2()
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V2, $0) }
        }
        var timebase = mach_timebase_info_data_t()
        guard status == 0, mach_timebase_info(&timebase) == KERN_SUCCESS, timebase.denom > 0 else {
            return nil
        }
        let ticks = Double(info.ri_user_time) + Double(info.ri_system_time)
        return ticks * Double(timebase.numer) / Double(timebase.denom) / nanosecondsPerSecond
    }

    /// Wake-ups of this process so far (idle-package plus interrupt wake-ups, `proc_pid_rusage` v4); nil when they
    /// cannot be read (brief T17 round B4).
    static func processWakeups() -> UInt64? {
        var info = rusage_info_v4()
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0)
            }
        }
        return status == 0 ? info.ri_pkg_idle_wkups + info.ri_interrupt_wkups : nil
    }

    private static func seconds(_ time: timeval) -> Double {
        Double(time.tv_sec) + Double(time.tv_usec) / microsecondsPerSecond
    }
}

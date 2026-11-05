import Darwin

/// Per-thread CPU time of this process (`task_threads` + `thread_info`), for the idle breakdown (brief T17 round B4):
/// which threads use the idle CPU. A snapshot maps each live thread's system-wide id to its name and CPU seconds;
/// `delta(from:to:)` gives each thread's use between two snapshots, grouped by name.
enum TermPerfThreadTimes {
    /// One thread's CPU time so far.
    struct Thread: Equatable {
        var name: String
        var seconds: Double
    }

    /// One group's CPU use between two snapshots.
    struct Use: Equatable {
        var name: String
        var threads: Int
        var seconds: Double
    }

    /// The name given to the main thread (it has no pthread name in a test process).
    static let mainName = "main"
    /// The name given to a thread without a pthread name.
    static let unnamed = "unnamed"
    private static let nanosecondsPerSecond = 1e9

    /// Every live thread, keyed by its system-wide id; the main thread is named `main`. Empty when the threads
    /// cannot be read. Called on the main thread (it names the calling thread `main`).
    @MainActor
    static func snapshot() -> [UInt64: Thread] {
        let main = mach_thread_self()
        defer { mach_port_deallocate(task_self_trap(), main) }
        var list: thread_act_array_t?
        var count: mach_msg_type_number_t = 0
        let task = task_self_trap()
        guard task_threads(task, &list, &count) == KERN_SUCCESS, let list else {
            return [:]
        }
        defer {
            for index in 0 ..< Int(count) {
                mach_port_deallocate(task, list[index])
            }
            let size = vm_size_t(Int(count) * MemoryLayout<thread_act_t>.stride)
            vm_deallocate(task, vm_address_t(UInt(bitPattern: list)), size)
        }
        var result: [UInt64: Thread] = [:]
        for index in 0 ..< Int(count) {
            let port = list[index]
            guard let id = identifier(port), var thread = extended(port) else {
                continue
            }
            if port == main {
                thread.name = mainName
            }
            result[id] = thread
        }
        return result
    }

    /// CPU seconds the calling thread has used so far; nil when they cannot be read.
    static func currentThreadSeconds() -> Double? {
        let port = mach_thread_self()
        defer { mach_port_deallocate(task_self_trap(), port) }
        return extended(port)?.seconds
    }

    /// CPU use per thread name between `before` and `after`, largest first. A thread that started in between counts
    /// in full; one that ended in between is lost (its time is only in the process total).
    static func delta(from before: [UInt64: Thread], to after: [UInt64: Thread]) -> [Use] {
        var groups: [String: Use] = [:]
        for (id, thread) in after {
            let used = thread.seconds - (before[id]?.seconds ?? 0)
            var use = groups[thread.name] ?? Use(name: thread.name, threads: 0, seconds: 0)
            use.threads += 1
            use.seconds += max(0, used)
            groups[thread.name] = use
        }
        return groups.values.sorted { $0.seconds == $1.seconds ? $0.name < $1.name : $0.seconds > $1.seconds }
    }

    private static func identifier(_ port: thread_act_t) -> UInt64? {
        var info = thread_identifier_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<thread_identifier_info_data_t>.size / MemoryLayout<natural_t>.size
        )
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                thread_info(port, thread_flavor_t(THREAD_IDENTIFIER_INFO), $0, &count)
            }
        }
        return status == KERN_SUCCESS ? info.thread_id : nil
    }

    private static func extended(_ port: thread_act_t) -> Thread? {
        var info = thread_extended_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<thread_extended_info_data_t>.size / MemoryLayout<natural_t>.size
        )
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                thread_info(port, thread_flavor_t(THREAD_EXTENDED_INFO), $0, &count)
            }
        }
        guard status == KERN_SUCCESS else {
            return nil
        }
        let name = withUnsafeBytes(of: info.pth_name) { raw in
            String(decoding: raw.prefix { $0 != 0 }, as: UTF8.self)
        }
        let nanoseconds = Double(info.pth_user_time) + Double(info.pth_system_time)
        return Thread(name: name.isEmpty ? unnamed : name, seconds: nanoseconds / nanosecondsPerSecond)
    }
}

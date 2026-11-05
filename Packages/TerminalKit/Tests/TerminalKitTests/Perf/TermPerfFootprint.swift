import Darwin

/// This process's `phys_footprint` (`task_info` with `TASK_VM_INFO`), the number Activity Monitor shows as memory
/// (brief T17 M7; used by the layer memory suite, brief T17-mem).
enum TermPerfFootprint {
    /// Bytes, or nil when `task_info` fails.
    static func bytes() -> UInt64? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size
        )
        let status = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                task_info(task_self_trap(), task_flavor_t(TASK_VM_INFO), $0, &count)
            }
        }
        return status == KERN_SUCCESS ? info.phys_footprint : nil
    }
}

import Darwin

/// A NULL-terminated array of `strdup`'d C strings (an `argv` or `envp`), owned by this object and freed in `deinit`.
///
/// Built completely before `kite_pty_spawn` (and its `fork`) is called, so the forked child never allocates for its
/// arguments.
final class CStringArray {
    private let base: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>
    /// Number of slots, including the terminating NULL.
    private let slotCount: Int

    /// Copies `strings`. Throws `PTYError.embeddedNUL` if one contains a NUL byte (it would be silently cut), and
    /// `PTYError.callFailed("strdup", ENOMEM)` if a copy cannot be allocated. Nothing leaks on either path.
    init(_ strings: [String]) throws(PTYError) {
        guard !strings.contains(where: { $0.utf8.contains(0) }) else {
            throw PTYError.embeddedNUL
        }
        let slotCount = strings.count + 1
        let base = UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>.allocate(capacity: slotCount)
        base.initialize(repeating: nil, count: slotCount)
        for (index, string) in strings.enumerated() {
            guard let copy = strdup(string) else {
                Self.release(base, slotCount: slotCount)
                throw PTYError.callFailed(call: "strdup", code: ENOMEM)
            }
            base[index] = copy
        }
        self.base = base
        self.slotCount = slotCount
    }

    deinit {
        Self.release(base, slotCount: slotCount)
    }

    /// Calls `body` with the NULL-terminated array; the pointer is valid only inside `body`.
    func withPointer<Result>(
        _ body: (UnsafePointer<UnsafeMutablePointer<CChar>?>) throws -> Result
    ) rethrows -> Result {
        try withExtendedLifetime(self) {
            try body(UnsafePointer(base))
        }
    }

    /// Frees every copied string and the array itself. Unset slots are `nil`, and `free(nil)` is a no-op.
    private static func release(_ base: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>, slotCount: Int) {
        for index in 0 ..< slotCount {
            free(base[index])
        }
        base.deinitialize(count: slotCount)
        base.deallocate()
    }
}

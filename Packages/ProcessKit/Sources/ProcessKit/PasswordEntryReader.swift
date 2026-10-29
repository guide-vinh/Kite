import Darwin

/// Reads the current user's account record with `getpwuid_r(getuid())`. Pure read, no state.
enum PasswordEntryReader {
    /// Used when `sysconf(_SC_GETPW_R_SIZE_MAX)` gives no hint.
    private static let fallbackBufferSize = 4096

    /// Calls `extract` with the entry while its string buffer is alive; `nil` when the lookup fails.
    static func currentUser<Value>(_ extract: (passwd) -> Value?) -> Value? {
        let suggested = sysconf(Int32(_SC_GETPW_R_SIZE_MAX))
        let size = suggested > 0 ? suggested : fallbackBufferSize
        var buffer = [CChar](repeating: 0, count: size)
        var entry = passwd()
        var result: UnsafeMutablePointer<passwd>?
        return buffer.withUnsafeMutableBufferPointer { storage -> Value? in
            guard getpwuid_r(getuid(), &entry, storage.baseAddress, storage.count, &result) == 0, result != nil
            else { return nil }
            return extract(entry)
        }
    }

    /// The C string as a `String`, or `nil` when the pointer is `nil` or the string is empty.
    static func string(_ pointer: UnsafeMutablePointer<CChar>?) -> String? {
        guard let pointer else { return nil }
        let value = String(cString: pointer)
        return value.isEmpty ? nil : value
    }
}

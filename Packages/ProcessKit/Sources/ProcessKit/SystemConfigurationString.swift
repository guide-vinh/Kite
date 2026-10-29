import Darwin

/// Reads a string-valued system configuration variable with `confstr(3)`.
enum SystemConfigurationString {
    /// The value for `name` (e.g. `_CS_PATH`), or `nil` when it is undefined, unreadable or empty.
    static func value(for name: Int32) -> String? {
        let length = confstr(name, nil, 0)
        guard length > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: length)
        guard confstr(name, &buffer, length) > 0 else { return nil }
        let bytes = buffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        let value = String(decoding: bytes, as: UTF8.self)
        return value.isEmpty ? nil : value
    }
}

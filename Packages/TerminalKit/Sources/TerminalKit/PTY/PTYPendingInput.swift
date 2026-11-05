/// The FIFO of input bytes that the PTY did not accept yet. A value type; `PTYWriter` keeps it under its lock.
///
/// Consumed bytes are dropped by moving a start index; the storage is compacted once the consumed prefix is at least
/// half of it, so each byte is copied a bounded number of times.
struct PTYPendingInput: Sendable {
    private var storage: [UInt8] = []
    private var start = 0

    var count: Int {
        storage.count - start
    }

    var isEmpty: Bool {
        count == 0
    }

    mutating func append(_ bytes: some Collection<UInt8>) {
        storage.append(contentsOf: bytes)
    }

    /// Drops the first `byteCount` pending bytes (at most `count`).
    mutating func removeFirst(_ byteCount: Int) {
        start += min(byteCount, count)
        if start == storage.count {
            removeAll()
        } else if start * 2 >= storage.count {
            storage.removeFirst(start)
            start = 0
        }
    }

    mutating func removeAll() {
        storage = []
        start = 0
    }

    /// Calls `body` with the pending bytes, oldest first.
    func withBytes<Result>(_ body: (UnsafeRawBufferPointer) -> Result) -> Result {
        storage[start...].withUnsafeBytes(body)
    }
}

/// Splits paths sent to `git check-ignore --stdin` into batches bounded by count AND by byte size.
enum ArgumentBatcher {
    /// Bytes a path occupies on stdin: its UTF-8 bytes plus the NUL terminator.
    static func byteCost(of argument: String) -> Int {
        argument.utf8.count + 1
    }

    /// Batches in input order. Each holds at most `maxCount` arguments and at most `maxBytes` bytes
    /// (see `byteCost`), except that a single argument larger than `maxBytes` forms a batch on its own.
    static func batches(_ arguments: [String], maxCount: Int, maxBytes: Int) -> [[String]] {
        var batches: [[String]] = []
        var current: [String] = []
        var currentBytes = 0
        for argument in arguments {
            let cost = byteCost(of: argument)
            if !current.isEmpty, current.count >= maxCount || currentBytes + cost > maxBytes {
                batches.append(current)
                current = []
                currentBytes = 0
            }
            current.append(argument)
            currentBytes += cost
        }
        if !current.isEmpty {
            batches.append(current)
        }
        return batches
    }
}

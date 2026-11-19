import Darwin

/// The machine's 1-minute load average (`getloadavg`), printed with the KE-D numbers so a busy machine shows.
enum ParityLoadAverage {
    /// The 1-minute load average; -1 when it cannot be read.
    static func oneMinute() -> Double {
        var loads = [Double](repeating: 0, count: 1)
        return getloadavg(&loads, 1) == 1 ? loads[0] : -1
    }
}

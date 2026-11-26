import Foundation

/// Memory and CPU of the copy at one moment, parsed from `ps -o rss=,%cpu= -p <pid>` (resident size in KiB, CPU in
/// percent of one core). Sampling needs no focus and sends no input.
public struct ProcessSample: Sendable, Equatable {
    public let residentKiB: Int
    public let cpuPercent: Double

    public init(residentKiB: Int, cpuPercent: Double) {
        self.residentKiB = residentKiB
        self.cpuPercent = cpuPercent
    }

    /// `nil` unless the output is exactly one line with an integer and a number.
    public static func parse(_ output: String) -> ProcessSample? {
        let lines = output.split(whereSeparator: \.isNewline).filter { !$0.allSatisfy(\.isWhitespace) }
        guard lines.count == 1 else { return nil }
        let fields = lines[0].split(whereSeparator: \.isWhitespace)
        guard fields.count == 2, let rss = Int(fields[0]), let cpu = Double(fields[1]) else { return nil }
        return ProcessSample(residentKiB: rss, cpuPercent: cpu)
    }

    public var summary: String {
        let mebibytes = Double(residentKiB) / Self.kibPerMib
        return "rss \(mebibytes.formatted(.number.precision(.fractionLength(1)))) MiB, cpu \(cpuPercent)%"
    }

    private static let kibPerMib = 1024.0
}

import Foundation

/// Writes the parts of a `TerminalScrollbackLineData` one after the other into its uninitialized byte buffer. Every
/// write checks its size against the buffer's own count and writes nothing when it would not fit (the caller sizes
/// the buffer for all parts, so that does not happen); `offset` is then the number of bytes initialized.
struct TerminalScrollbackLineWriter {
    private let buffer: UnsafeMutableRawBufferPointer
    private(set) var offset = 0

    init(buffer: UnsafeMutableRawBufferPointer) {
        self.buffer = buffer
    }

    /// True when `size` more bytes fit.
    private func fits(_ size: Int) -> Bool {
        size >= 0 && size <= buffer.count - offset
    }

    /// Writes `scalars` with `width` bytes each (1, 2 or 4; each value must fit). A `while` loop over locals: the
    /// one-byte case runs for every plain line that scrolls off.
    mutating func write(_ scalars: UnsafeBufferPointer<Unicode.Scalar>, width: Int) {
        guard fits(scalars.count * width) else {
            return
        }
        var index = 0
        switch width {
        case MemoryLayout<UInt8>.size:
            while index < scalars.count {
                buffer[offset + index] = UInt8(truncatingIfNeeded: scalars[index].value)
                index += 1
            }
        case MemoryLayout<UInt16>.size:
            while index < scalars.count {
                let value = UInt16(truncatingIfNeeded: scalars[index].value)
                buffer.storeBytes(of: value, toByteOffset: offset + index * width, as: UInt16.self)
                index += 1
            }
        default:
            while index < scalars.count {
                buffer.storeBytes(of: scalars[index].value, toByteOffset: offset + index * width, as: UInt32.self)
                index += 1
            }
        }
        offset += scalars.count * width
    }

    /// Writes `values` as they are in memory.
    mutating func write<Value: BitwiseCopyable>(_ values: UnsafeBufferPointer<Value>) {
        let size = values.count * MemoryLayout<Value>.stride
        guard fits(size), let base = buffer.baseAddress else {
            return
        }
        if let source = values.baseAddress {
            (base + offset).copyMemory(from: source, byteCount: size)
        }
        offset += size
    }

    /// Writes `runs` in their compact form (`TerminalCompactStyleRun.size` bytes each); every run must fit it.
    mutating func writeCompact(_ runs: UnsafeBufferPointer<TerminalStyleRun>) {
        let size = TerminalCompactStyleRun.size
        guard fits(runs.count * size) else {
            return
        }
        var index = 0
        while index < runs.count {
            let compact = TerminalCompactStyleRun(runs[index])
            buffer.storeBytes(of: compact.word, toByteOffset: offset, as: UInt64.self)
            buffer.storeBytes(of: compact.extra, toByteOffset: offset + MemoryLayout<UInt64>.size, as: UInt16.self)
            offset += size
            index += 1
        }
    }

    /// Writes one byte per width (its raw value).
    mutating func writeWidths(_ widths: UnsafeBufferPointer<TerminalCellWidth>) {
        guard fits(widths.count) else {
            return
        }
        var index = 0
        while index < widths.count {
            buffer[offset + index] = widths[index].rawValue
            index += 1
        }
        offset += widths.count
    }
}

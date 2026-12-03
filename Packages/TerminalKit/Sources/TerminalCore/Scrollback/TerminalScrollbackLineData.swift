import Foundation

/// The characters, per-cell parts and style runs of a scrollback line in one byte array, so a line costs one
/// allocation (round B3 of brief T17; before, up to four arrays, each with its own 32-byte header and allocator
/// rounding). Layout, each part packed after the previous one:
///
/// 1. the scalars, `scalarWidth` bytes each: 1 when every scalar is at most U+00FF, 2 when every scalar is in the
///    Basic Multilingual Plane, 4 otherwise;
/// 2. per stored cell, the offset of its first scalar (`UInt16`), then per stored cell its width (one byte); both
///    only on a line that is not simple (`cellCount` 0 on a simple line);
/// 3. the style runs, `runSize` bytes each: `TerminalCompactStyleRun.size` (10) when no run of the line has an
///    underline colour, else `MemoryLayout<TerminalStyleRun>.stride` (14).
///
/// The in-memory layout of `UInt16`, `UInt32` and `TerminalStyleRun` is used as is: the bytes never leave the
/// process. Every read checks its range against the array's own count. The initializer always picks the narrowest
/// scalar width, so equal parts give equal values.
struct TerminalScrollbackLineData: Sendable, Equatable {
    private(set) var bytes = ContiguousArray<UInt8>()
    /// Number of stored scalars (at most `maxColumns` × `maxScalarsPerCell`, so 16 bits are enough).
    private var storedScalarCount: UInt16 = 0
    /// Number of stored cells when the line is not simple; 0 on a simple line (one scalar per cell).
    private var storedCellCount: UInt16 = 0
    private var storedRunCount: UInt16 = 0
    /// Bytes per scalar: 1, 2 or 4.
    private(set) var scalarWidth: UInt8 = 1
    /// Bytes per style run: `TerminalCompactStyleRun.size` or `fullRunSize`; 0 without runs.
    private(set) var runSize: UInt8 = 0

    private static let fullRunSize = MemoryLayout<TerminalStyleRun>.stride
    private static let startSize = MemoryLayout<UInt16>.size
    private static let widthSize = MemoryLayout<UInt8>.size

    /// An empty line's data.
    init() {}

    /// Packs `scalars`, the per-cell `starts` and `widths` (empty on a simple line; equal counts) and `runs`.
    init(
        scalars: ContiguousArray<Unicode.Scalar>,
        starts: ContiguousArray<UInt16>,
        widths: ContiguousArray<TerminalCellWidth>,
        runs: ContiguousArray<TerminalStyleRun>
    ) {
        self = scalars.withUnsafeBufferPointer { buffer in
            TerminalScrollbackLineData(
                scalars: buffer,
                valueBits: Self.valueBits(of: buffer),
                starts: starts,
                widths: widths,
                runs: runs
            )
        }
    }

    /// Packs `scalars` (whose values OR to `valueBits`), the per-cell `starts` and `widths` (empty on a simple
    /// line; equal counts) and `runs`.
    init(
        scalars: UnsafeBufferPointer<Unicode.Scalar>,
        valueBits: UInt32,
        starts: ContiguousArray<UInt16>,
        widths: ContiguousArray<TerminalCellWidth>,
        runs: ContiguousArray<TerminalStyleRun>
    ) {
        self = starts.withUnsafeBufferPointer { startBuffer in
            widths.withUnsafeBufferPointer { widthBuffer in
                TerminalScrollbackLineData(
                    scalars: scalars, valueBits: valueBits, starts: startBuffer, widths: widthBuffer, runs: runs
                )
            }
        }
    }

    /// Packs `scalars` (whose values OR to `valueBits`), the per-cell `starts` and `widths` (empty on a simple
    /// line; equal counts) and `runs`. The per-cell parts come in buffers, so a caller can build them without
    /// growing arrays (RESTOREPERF: a restored tab's lines with wide characters).
    init(
        scalars: UnsafeBufferPointer<Unicode.Scalar>,
        valueBits: UInt32,
        starts: UnsafeBufferPointer<UInt16>,
        widths: UnsafeBufferPointer<TerminalCellWidth>,
        runs: ContiguousArray<TerminalStyleRun>
    ) {
        let width = Self.scalarWidth(for: valueBits)
        let cellCount = min(starts.count, widths.count)
        let isCompact = runs.allSatisfy(TerminalCompactStyleRun.fits)
        let runBytes = runs.count * (isCompact ? TerminalCompactStyleRun.size : Self.fullRunSize)
        let total = scalars.count * width + cellCount * (Self.startSize + Self.widthSize) + runBytes
        guard total > 0 else {
            return
        }
        storedScalarCount = UInt16(truncatingIfNeeded: scalars.count)
        storedCellCount = UInt16(truncatingIfNeeded: cellCount)
        storedRunCount = UInt16(truncatingIfNeeded: runs.count)
        scalarWidth = UInt8(width)
        runSize = runs.isEmpty ? 0 : UInt8(isCompact ? TerminalCompactStyleRun.size : Self.fullRunSize)
        bytes = ContiguousArray(unsafeUninitializedCapacity: total) { buffer, initialized in
            var writer = TerminalScrollbackLineWriter(buffer: UnsafeMutableRawBufferPointer(buffer))
            writer.write(scalars, width: width)
            writer.write(UnsafeBufferPointer(rebasing: starts[0 ..< cellCount]))
            writer.writeWidths(UnsafeBufferPointer(rebasing: widths[0 ..< cellCount]))
            runs.withUnsafeBufferPointer { isCompact ? writer.writeCompact($0) : writer.write($0) }
            initialized = writer.offset
        }
    }

    /// The bitwise OR of the values of `scalars`. A `while` loop: `reduce` is an unspecialised generic call per scalar
    /// in debug builds (G10a).
    private static func valueBits(of scalars: UnsafeBufferPointer<Unicode.Scalar>) -> UInt32 {
        var bits: UInt32 = 0
        var index = 0
        while index < scalars.count {
            bits |= scalars[index].value
            index += 1
        }
        return bits
    }

    /// Bytes per scalar for scalars whose values OR to `valueBits`.
    private static func scalarWidth(for valueBits: UInt32) -> Int {
        if valueBits <= UInt32(UInt8.max) {
            return MemoryLayout<UInt8>.size
        }
        return valueBits <= UInt32(UInt16.max) ? MemoryLayout<UInt16>.size : MemoryLayout<UInt32>.size
    }

    var scalarCount: Int {
        Int(storedScalarCount)
    }

    /// Stored cells on a line that is not simple; 0 on a simple line.
    var cellCount: Int {
        Int(storedCellCount)
    }

    var styleRunCount: Int {
        Int(storedRunCount)
    }

    private var startsOffset: Int {
        scalarCount * Int(scalarWidth)
    }

    private var widthsOffset: Int {
        startsOffset + cellCount * Self.startSize
    }

    private var runsOffset: Int {
        widthsOffset + cellCount * Self.widthSize
    }

    /// The scalar at `index`; a blank when `index` is out of range.
    func scalar(at index: Int) -> Unicode.Scalar {
        guard index >= 0, index < scalarCount else {
            return TerminalCell.blankScalar
        }
        if scalarWidth == 1 {
            // The common case (ASCII and Latin-1), read with the array's own checked subscript.
            return Unicode.Scalar(bytes[index])
        }
        let offset = index * Int(scalarWidth)
        let value: UInt32? = scalarWidth == 2 ? load(UInt16.self, at: offset).map(UInt32.init)
            : load(UInt32.self, at: offset)
        // Only scalar values are stored, so the blank is unreachable for an index in range.
        return value.flatMap(Unicode.Scalar.init) ?? TerminalCell.blankScalar
    }

    /// The offset of the first scalar of cell `index` (a line that is not simple); 0 when out of range.
    func scalarStart(ofCell index: Int) -> Int {
        guard index >= 0, index < cellCount else {
            return 0
        }
        return Int(load(UInt16.self, at: startsOffset + index * Self.startSize) ?? 0)
    }

    /// The width of cell `index` (a line that is not simple); narrow when out of range.
    func width(ofCell index: Int) -> TerminalCellWidth {
        guard index >= 0, index < cellCount, let raw = load(UInt8.self, at: widthsOffset + index * Self.widthSize)
        else {
            return .narrow
        }
        return TerminalCellWidth(rawValue: raw) ?? .narrow
    }

    /// Style run `index`; `nil` when out of range.
    func styleRun(at index: Int) -> TerminalStyleRun? {
        guard index >= 0, index < styleRunCount else {
            return nil
        }
        let offset = runsOffset + index * Int(runSize)
        guard Int(runSize) == TerminalCompactStyleRun.size else {
            return load(TerminalStyleRun.self, at: offset)
        }
        return compactRun(at: offset)?.run
    }

    /// The style of style run `index` (without building the run for a compact one); `nil` when out of range.
    func style(ofRun index: Int) -> TerminalStyle? {
        guard index >= 0, index < styleRunCount else {
            return nil
        }
        let offset = runsOffset + index * Int(runSize)
        guard Int(runSize) == TerminalCompactStyleRun.size else {
            return load(TerminalStyleRun.self, at: offset)?.style
        }
        return compactRun(at: offset)?.style
    }

    private func compactRun(at offset: Int) -> TerminalCompactStyleRun? {
        guard let word = load(UInt64.self, at: offset),
              let extra = load(UInt16.self, at: offset + MemoryLayout<UInt64>.size)
        else {
            return nil
        }
        return TerminalCompactStyleRun(word: word, extra: extra)
    }

    /// The first column of style run `index`, read without unpacking its style; 0 when out of range.
    func styleRunStart(at index: Int) -> Int {
        guard index >= 0, index < styleRunCount else {
            return 0
        }
        let offset = runsOffset + index * Int(runSize)
        guard Int(runSize) == TerminalCompactStyleRun.size else {
            return Int(load(UInt16.self, at: offset + TerminalStyleRun.startOffset) ?? 0)
        }
        return load(UInt64.self, at: offset).map(TerminalCompactStyleRun.start(of:)) ?? 0
    }

    /// The value of type `type` stored at byte `offset`, or `nil` when it would reach past the array.
    private func load<Value: BitwiseCopyable>(_ type: Value.Type, at offset: Int) -> Value? {
        bytes.withUnsafeBytes { raw in
            guard offset >= 0, offset <= raw.count - MemoryLayout<Value>.size else {
                return nil
            }
            return raw.loadUnaligned(fromByteOffset: offset, as: type)
        }
    }
}

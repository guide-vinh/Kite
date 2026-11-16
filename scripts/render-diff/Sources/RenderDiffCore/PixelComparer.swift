/// Compares two RGBA buffers pixel by pixel.
public enum PixelComparer {
    /// A pixel is changed when any channel differs by more than `tolerance`. Nil when the sizes differ.
    public static func compare(_ first: PixelBuffer, _ second: PixelBuffer, tolerance: UInt8) -> PixelComparison? {
        guard first.size == second.size else { return nil }
        var bounds = ChangeBounds()
        first.bytes.withUnsafeBufferPointer { lhs in
            second.bytes.withUnsafeBufferPointer { rhs in
                for row in 0 ..< first.height {
                    scan(row: row, width: first.width, lhs: lhs, rhs: rhs, tolerance: Int(tolerance), into: &bounds)
                }
            }
        }
        return bounds.comparison
    }

    private static func scan(
        row: Int,
        width: Int,
        lhs: UnsafeBufferPointer<UInt8>,
        rhs: UnsafeBufferPointer<UInt8>,
        tolerance: Int,
        into bounds: inout ChangeBounds
    ) {
        let rowStart = row * width * PixelBuffer.bytesPerPixel
        for column in 0 ..< width {
            let offset = rowStart + column * PixelBuffer.bytesPerPixel
            if differs(lhs, rhs, at: offset, tolerance: tolerance) {
                bounds.add(column: column, row: row)
            }
        }
    }

    @inline(__always)
    private static func differs(
        _ lhs: UnsafeBufferPointer<UInt8>,
        _ rhs: UnsafeBufferPointer<UInt8>,
        at offset: Int,
        tolerance: Int
    ) -> Bool {
        for channel in 0 ..< PixelBuffer.bytesPerPixel
            where abs(Int(lhs[offset + channel]) - Int(rhs[offset + channel])) > tolerance
        {
            return true
        }
        return false
    }
}

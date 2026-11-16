/// Accumulates changed pixels into a count and a bounding box.
struct ChangeBounds {
    private(set) var count = 0
    private var minX = Int.max
    private var minY = Int.max
    private var maxX = Int.min
    private var maxY = Int.min

    mutating func add(column: Int, row: Int) {
        count += 1
        minX = min(minX, column)
        minY = min(minY, row)
        maxX = max(maxX, column)
        maxY = max(maxY, row)
    }

    var comparison: PixelComparison {
        guard count > 0 else { return PixelComparison(changedPixels: 0, box: nil) }
        let box = PixelBox(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
        return PixelComparison(changedPixels: count, box: box)
    }
}

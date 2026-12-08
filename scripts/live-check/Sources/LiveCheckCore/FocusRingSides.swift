import CoreGraphics

/// Which sides of a focus ring a screenshot shows around an item (USAGE h4). A side counts when one line of pixels near
/// the item's edge, inside `container`, is ring coloured along its straight part: a ring the container cuts misses the
/// sides that lie outside. Pure.
public enum FocusRingSides {
    public enum Side: String, CaseIterable, Sendable {
        case left, right, top, bottom
    }

    /// How far inside or outside the item's edge the ring may lie, in points.
    static let reach: CGFloat = 12
    /// The part of each side's ends left out (the round corners), in points.
    static let corner: CGFloat = 11
    /// A ring pixel is this much more blue than red (the accent, and the system's blue ring).
    static let blueOverRed = 50
    static let share = 0.95

    /// `item` and `container` in pixels of `image`; `scale` is pixels per point.
    public static func shown(
        in image: RGBAImage, item: CGRect, container: CGRect, scale: CGFloat
    ) -> Set<Side> {
        let inside = container.insetBy(dx: scale, dy: scale)
            .intersection(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let reach = reach * scale
        let corner = corner * scale
        let columns = Int((item.minX + reach).rounded(.up)) ..< max(
            Int(item.maxX - reach), Int((item.minX + reach).rounded(.up)) + 1
        )
        let rows = Int(item.minY + corner) ..< max(Int(item.maxY - corner), Int(item.minY + corner) + 1)
        func column(near edge: CGFloat) -> Bool {
            lines(near: edge, reach: reach, from: inside.minX, to: inside.maxX).contains { x in
                isRing(rows.map { (x, $0) }, in: image)
            }
        }
        func row(near edge: CGFloat) -> Bool {
            // Half the corner: a wider reach would take the opposite side of a low item.
            lines(near: edge, reach: corner / 2, from: inside.minY, to: inside.maxY).contains { y in
                isRing(columns.dropFirst(Int(corner)).dropLast(Int(corner)).map { ($0, y) }, in: image)
            }
        }
        var sides: Set<Side> = []
        if column(near: item.minX) {
            sides.insert(.left)
        }
        if column(near: item.maxX) {
            sides.insert(.right)
        }
        if row(near: item.minY) {
            sides.insert(.top)
        }
        if row(near: item.maxY) {
            sides.insert(.bottom)
        }
        return sides
    }

    private static func lines(near edge: CGFloat, reach: CGFloat, from: CGFloat, to: CGFloat) -> Range<Int> {
        let first = Int(max(edge - reach, from).rounded(.up))
        return first ..< max(Int(min(edge + reach, to)), first)
    }

    private static func isRing(_ points: [(x: Int, y: Int)], in image: RGBAImage) -> Bool {
        let hits = points.count { point in
            guard point.x >= 0, point.x < image.width, point.y >= 0, point.y < image.height else { return false }
            let offset = image.offset(x: point.x, y: point.y)
            return Int(image.bytes[offset + 2]) - Int(image.bytes[offset]) >= blueOverRed
        }
        return !points.isEmpty && Double(hits) >= share * Double(points.count)
    }
}

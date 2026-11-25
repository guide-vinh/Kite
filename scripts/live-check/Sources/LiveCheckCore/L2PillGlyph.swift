import Foundation

/// The shape of the glyph drawn in a pill's mark box (L2.ai.codexPill): which pixels are ink, that is, differ from the
/// box's most common colour (the pill's plate) by more than `Limits.pillInkChannelDelta` in a colour channel. Two
/// marks are compared by the overlap of their ink (intersection over union), at the best offset up to
/// `Limits.pillGlyphShift` pixels each way, so a pill that sits half a point further does not count as another glyph.
public struct L2PillGlyph: Sendable, Equatable {
    public let width: Int
    public let height: Int
    /// Row-major, `width` × `height`.
    public let ink: [Bool]

    public init(width: Int, height: Int, ink: [Bool]) {
        self.width = width
        self.height = height
        self.ink = ink
    }

    public init(image: RGBAImage) {
        let background = Self.mostCommonColour(image)
        var ink: [Bool] = []
        ink.reserveCapacity(image.pixelCount)
        for y in 0 ..< image.height {
            for x in 0 ..< image.width {
                let index = image.offset(x: x, y: y)
                ink.append((0 ..< Self.colourChannels).contains { channel in
                    abs(Int(image.bytes[index + channel]) - Int(background[channel])) > Limits.pillInkChannelDelta
                })
            }
        }
        self.init(width: image.width, height: image.height, ink: ink)
    }

    public var inkCount: Int {
        ink.filter(\.self).count
    }

    /// Whether a glyph is drawn at all.
    public var hasGlyph: Bool {
        inkCount >= Limits.pillMinimumInkPixels
    }

    /// The best intersection over union of the two ink masks over the allowed offsets; 0 when the sizes differ or
    /// neither has ink.
    public func overlap(with other: L2PillGlyph) -> Double {
        guard width == other.width, height == other.height else { return 0 }
        let shifts = -Limits.pillGlyphShift ... Limits.pillGlyphShift
        var best = 0.0
        for dx in shifts {
            for dy in shifts {
                best = max(best, overlap(with: other, dx: dx, dy: dy))
            }
        }
        return best
    }

    private func overlap(with other: L2PillGlyph, dx: Int, dy: Int) -> Double {
        var both = 0
        var either = 0
        for y in 0 ..< height {
            for x in 0 ..< width {
                let mine = ink[y * width + x]
                let ox = x + dx
                let oy = y + dy
                let theirs = ox >= 0 && oy >= 0 && ox < width && oy < height && other.ink[oy * width + ox]
                both += mine && theirs ? 1 : 0
                either += mine || theirs ? 1 : 0
            }
        }
        return either == 0 ? 0 : Double(both) / Double(either)
    }

    private static let colourChannels = 3

    private static func mostCommonColour(_ image: RGBAImage) -> [UInt8] {
        var counts: [[UInt8]: Int] = [:]
        for y in 0 ..< image.height {
            for x in 0 ..< image.width {
                let index = image.offset(x: x, y: y)
                counts[Array(image.bytes[index ..< index + colourChannels]), default: 0] += 1
            }
        }
        // A tie goes to the lower colour, so the same image always gives the same background.
        let most = counts.max { first, second in
            first.value == second.value
                ? second.key.lexicographicallyPrecedes(first.key) : first.value < second.value
        }
        return most?.key ?? Array(repeating: 0, count: colourChannels)
    }
}

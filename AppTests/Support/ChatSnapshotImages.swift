import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Invented images for the Chat renders: a gauge (an arc around "72%"-like marks) drawn as PNG bytes, clipped at the
/// top unless `fixed` (the sample's before and after screenshots).
enum ChatSnapshotImages {
    private struct DrawingFailed: Error {}

    static func gauge(width: Int, height: Int, fixed: Bool) throws -> Data {
        guard let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw DrawingFailed()
        }
        context.setFillColor(CGColor(red: 0.97, green: 0.97, blue: 0.98, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let centre = CGPoint(x: CGFloat(width) / 2, y: CGFloat(height) * (fixed ? 0.5 : 0.62))
        let radius = CGFloat(min(width, height)) * 0.34
        context.setLineWidth(radius * 0.28)
        context.setLineCap(.butt)
        context.setStrokeColor(CGColor(red: 0.75, green: 0.86, blue: 0.98, alpha: 1))
        context.addArc(center: centre, radius: radius, startAngle: -.pi / 4, endAngle: .pi * 1.25, clockwise: false)
        context.strokePath()
        context.setStrokeColor(CGColor(red: 0.04, green: 0.52, blue: 1, alpha: 1))
        context.addArc(center: centre, radius: radius, startAngle: .pi * 0.55, endAngle: .pi * 1.25, clockwise: false)
        context.strokePath()
        context.setFillColor(CGColor(red: 0.2, green: 0.2, blue: 0.24, alpha: 1))
        context.fill(CGRect(
            x: centre.x - radius * 0.3,
            y: centre.y - radius * 0.08,
            width: radius * 0.6,
            height: radius * 0.16
        ))
        guard let image = context.makeImage() else {
            throw DrawingFailed()
        }
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            data as CFMutableData,
            UTType.png.identifier as CFString,
            1,
            nil
        ) else {
            throw DrawingFailed()
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw DrawingFailed()
        }
        return data as Data
    }
}

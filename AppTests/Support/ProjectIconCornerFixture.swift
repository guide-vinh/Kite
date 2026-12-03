import CoreGraphics
import CoreKit
import Foundation
@testable import Kite
import SwiftUI

/// Invented orange project icons for the corner tests (RAILCORNER, PO 2026-12-03: a light fringe at the corners of an
/// icon tile): the three kinds of opaque-enough icon that fill the avatar (`ProjectIconFit.fill`), each as the provider
/// hands it over (transparent margins already trimmed), at the provider's pixel size.
@MainActor
enum ProjectIconCornerFixture {
    enum Kind: String, CaseIterable, Sendable {
        /// (a) An opaque square, edge to edge.
        case fullBleed
        /// (b) A macOS / iOS style rounded square with its own transparent corners (its margin trimmed away).
        case roundedTransparent
        /// (b) The same with rounder corners than the avatar's (an Android-style squircle).
        case roundedTransparentLarge
        /// (c) A rounded square exported on an opaque white square: white pixels at the corners.
        case roundedOnWhite
        /// (c) The same with rounder corners than the avatar's.
        case roundedOnWhiteLarge
    }

    /// The icon's colour (sRGB): an orange, where a light fringe shows most.
    static let orange = (red: 0.96, green: 0.45, blue: 0.1)
    /// An app icon's own corner radius, as a share of its side (the macOS / iOS template's).
    static let appIconRadius = 0.225
    /// A rounder icon's corner radius, as a share of its side.
    static let largeRadius = 0.3

    static func url(of kind: Kind) -> URL {
        URL(filePath: "/projects/corner-\(kind.rawValue)", directoryHint: .isDirectory)
    }

    /// A store with every kind's icon loaded.
    static func store() async -> ProjectIconStore {
        var icons: [URL: ProjectIcon] = [:]
        for kind in Kind.allCases {
            icons[url(of: kind)] = image(kind).map { ProjectIcon(image: $0, source: url(of: kind)) }
        }
        let store = ProjectIconStore(provider: FakeProjectIconProvider(icons: icons), isEnabled: true)
        for kind in Kind.allCases {
            await store.load(url(of: kind))
        }
        return store
    }

    static func image(_ kind: Kind) -> CGImage? {
        let side = Limits.projectIcons.pixelSize
        guard let space = CGColorSpace(name: CGColorSpace.sRGB), let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }
        let bounds = CGRect(x: 0, y: 0, width: side, height: side)
        let orangeColor = CGColor(srgbRed: orange.red, green: orange.green, blue: orange.blue, alpha: 1)
        switch kind {
        case .fullBleed:
            context.setFillColor(orangeColor)
            context.fill(bounds)
        case .roundedTransparent, .roundedTransparentLarge, .roundedOnWhite, .roundedOnWhiteLarge:
            if kind == .roundedOnWhite || kind == .roundedOnWhiteLarge {
                context.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
                context.fill(bounds)
            }
            let large = kind == .roundedTransparentLarge || kind == .roundedOnWhiteLarge
            let radius = CGFloat(side) * (large ? largeRadius : appIconRadius)
            context.addPath(RoundedRectangle(cornerRadius: radius, style: .continuous).path(in: bounds).cgPath)
            context.setFillColor(orangeColor)
            context.fillPath()
        }
        return context.makeImage()
    }
}

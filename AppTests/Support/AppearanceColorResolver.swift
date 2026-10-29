import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Resolves dynamic `NSColor`s (system and asset colors) to sRGB components under a given appearance.
@MainActor
enum AppearanceColorResolver {
    static let appearances: [(name: String, appearance: NSAppearance.Name)] = [
        ("light", .aqua), ("dark", .darkAqua),
    ]

    static func resolve(_ color: NSColor, in name: NSAppearance.Name) throws -> RGBA {
        let appearance = try #require(NSAppearance(named: name))
        var resolved: RGBA?
        appearance.performAsCurrentDrawingAppearance {
            if let srgb = color.usingColorSpace(.sRGB) {
                resolved = RGBA(
                    red: Double(srgb.redComponent),
                    green: Double(srgb.greenComponent),
                    blue: Double(srgb.blueComponent),
                    alpha: Double(srgb.alphaComponent)
                )
            }
        }
        return try #require(resolved, "color \(color) has no sRGB representation")
    }

    static func asset(_ name: ColorAssetName, in appearance: NSAppearance.Name) throws -> RGBA {
        try resolve(#require(NSColor(named: name.rawValue)), in: appearance)
    }

    static func rgba(_ color: TerminalColor) -> RGBA {
        RGBA(red: color.red, green: color.green, blue: color.blue, alpha: color.alpha)
    }
}

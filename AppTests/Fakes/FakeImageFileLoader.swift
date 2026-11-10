import CoreGraphics
import CoreKit
import Foundation
import os

/// `ImageFileLoading` over preset results: URLs without one are `.undecodable` (so an image file in a test that does
/// not care falls back to the text service, the binary notice). Records every call with its limits and whether it ran
/// on the main thread.
final class FakeImageFileLoader: ImageFileLoading {
    struct Call: Equatable {
        let url: URL
        let limits: ImageFileLimits
        let onMainThread: Bool
    }

    private struct State {
        var results: [URL: ImageFileLoadResult] = [:]
        var calls: [Call] = []
    }

    private let state = OSAllocatedUnfairLock(initialState: State())

    func setResult(_ result: ImageFileLoadResult, for url: URL) {
        state.withLock { $0.results[url.standardizedFileURL] = result }
    }

    /// Sets a decoded `width` × `height` image of `fileSize` bytes for `url`.
    func setImage(width: Int, height: Int, fileSize: Int64, for url: URL) throws {
        try setResult(
            .image(DecodedImage(image: Self.image(width: width, height: height), fileSize: fileSize)),
            for: url
        )
    }

    var calls: [Call] {
        state.withLock(\.calls)
    }

    func load(_ url: URL, limits: ImageFileLimits) async -> ImageFileLoadResult {
        let onMainThread = pthread_main_np() != 0
        return state.withLock { state in
            state.calls.append(Call(url: url, limits: limits, onMainThread: onMainThread))
            return state.results[url.standardizedFileURL] ?? .undecodable
        }
    }

    /// A solid image with a transparent half, for renders and size checks.
    static func image(width: Int, height: Int) throws -> CGImage {
        let context = try CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ).orThrow()
        context.setFillColor(CGColor(red: 0.22, green: 0.47, blue: 0.82, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
        context.setFillColor(CGColor(red: 0.95, green: 0.62, blue: 0.2, alpha: 0.6))
        context.fillEllipse(in: CGRect(x: width / 4, y: height / 4, width: width / 2, height: height / 2))
        return try context.makeImage().orThrow()
    }
}

private struct MissingValue: Error {}

private extension Optional {
    func orThrow() throws -> Wrapped {
        guard let self else {
            throw MissingValue()
        }
        return self
    }
}

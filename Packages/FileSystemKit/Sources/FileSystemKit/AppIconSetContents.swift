import Foundation

/// The images an Xcode `*.appiconset`'s `Contents.json` lists, with their pixel sizes. Pure: parses the data it is
/// given.
struct AppIconSetContents: Sendable, Equatable {
    struct Image: Sendable, Equatable {
        /// A plain file name inside the icon set (names with a `/` or naming `..` are dropped while parsing).
        let filename: String
        /// The longest side in pixels (`size` × `scale`); 0 when the entry gives no size.
        let pixelSize: Int
    }

    let images: [Image]

    /// The images to try for an icon of `targetPixelSize`: the smallest one at least that large (else the largest),
    /// then the rest from largest to smallest; each file name once.
    func candidates(forPixelSize targetPixelSize: Int) -> [String] {
        var seen = Set<String>()
        let unique = images.filter { seen.insert($0.filename).inserted }
        let largestFirst = unique.sorted { $0.pixelSize > $1.pixelSize }
        let firstChoice = largestFirst.last { $0.pixelSize >= targetPixelSize } ?? largestFirst.first
        guard let firstChoice else {
            return []
        }
        return [firstChoice.filename] + largestFirst.map(\.filename).filter { $0 != firstChoice.filename }
    }

    /// `nil` when `data` is not an icon set's `Contents.json`.
    init?(data: Data) {
        let file: ContentsFile
        do {
            file = try JSONDecoder().decode(ContentsFile.self, from: data)
        } catch {
            return nil // Not a valid catalog file: the search goes on with the next place.
        }
        images = file.images.compactMap { entry in
            guard let filename = entry.filename, Self.isPlainName(filename) else {
                return nil
            }
            return Image(filename: filename, pixelSize: Self.pixelSize(size: entry.size, scale: entry.scale))
        }
    }

    init(images: [Image]) {
        self.images = images
    }

    /// `"512x512"` at `"2x"` → 1024; a missing scale is 1x; anything unreadable is 0.
    static func pixelSize(size: String?, scale: String?) -> Int {
        guard let side = size?.split(separator: "x").first.flatMap({ Double($0) }) else {
            return 0
        }
        let factor = scale.flatMap { Double($0.trimmingCharacters(in: CharacterSet(charactersIn: "x"))) } ?? 1
        return Int((side * factor).rounded())
    }

    private static func isPlainName(_ name: String) -> Bool {
        !name.isEmpty && !name.contains("/") && name != "." && name != ".."
    }

    private struct ContentsFile: Decodable {
        let images: [Entry]
    }

    private struct Entry: Decodable {
        let filename: String?
        let size: String?
        let scale: String?
    }
}

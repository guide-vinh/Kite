import Foundation

/// Check Z's reading of the image tab's bar: the size info ("640 × 400 pixels, 2 KB") and the zoom ("53%").
public enum EditorImageText {
    /// The info names the image's pixel size.
    public static func showsPixelSize(_ info: String, width: Int, height: Int) -> Bool {
        info.contains("\(width) × \(height) pixels")
    }

    /// The zoom percentage as a number ("150%", "150 %", "1,250%" → 150, 150, 1250); `nil` for any other text.
    public static func percent(_ text: String) -> Int? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard trimmed.hasSuffix("%") else { return nil }
        let digits = trimmed.dropLast().filter { !$0.isWhitespace && $0 != "," && $0 != "." }
        guard !digits.isEmpty, digits.allSatisfy(\.isASCII), digits.allSatisfy(\.isNumber) else { return nil }
        return Int(digits)
    }
}

import Foundation

/// `render-diff <dirA> <dirB> [--tolerance n]`.
struct Arguments {
    static let toleranceFlag = "--tolerance"

    let folderA: URL
    let folderB: URL
    let tolerance: UInt8

    init(_ arguments: [String]) throws {
        var folders: [String] = []
        var tolerance: UInt8 = 0
        var remaining = arguments[...]
        while let argument = remaining.popFirst() {
            if argument == Self.toleranceFlag {
                guard let value = remaining.popFirst() else { throw RenderDiffError.usage }
                guard let parsed = UInt8(value) else { throw RenderDiffError.badTolerance(value) }
                tolerance = parsed
            } else if argument.hasPrefix("-") {
                throw RenderDiffError.usage
            } else {
                folders.append(argument)
            }
        }
        guard folders.count == 2 else { throw RenderDiffError.usage }
        folderA = URL(filePath: folders[0], directoryHint: .isDirectory)
        folderB = URL(filePath: folders[1], directoryHint: .isDirectory)
        self.tolerance = tolerance
    }
}

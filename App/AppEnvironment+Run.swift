import CoreKit
import FileSystemKit
import Foundation
import ProcessKit

/// The Run segment's services of the composition root (step 47): FileSystemKit's task detector, ProcessKit's problem
/// parser, and the manifest names the file-event check watches, taken from the detector's own parsers so the two
/// never disagree.
extension AppEnvironment {
    /// The names task detection reads (`ProjectTaskDetector`): the root Makefile names, `package.json` and its
    /// lockfiles, and `Package.swift` down to the locator's depth.
    nonisolated static let runManifestNames = RunManifestNames(
        rootNames: Set(MakefileTargetParser.fileNames)
            .union([PackageScriptsParser.fileName, SwiftPackageLocator.manifestName])
            .union(PackageScriptsParser.lockfiles.map(\.name)),
        nestedName: SwiftPackageLocator.manifestName,
        maxDepth: FileSystemLimits.swiftPackageSearchDepth,
        skippedFolderNames: SwiftPackageLocator.skippedFolderNames
    )

    nonisolated static func runServices(loggerFactory: LoggerFactory) -> RunServices {
        RunServices(
            detector: ProjectTaskDetector(loggerFactory: loggerFactory),
            parser: BuildOutputProblemParser(),
            manifests: RunManifestProbe(names: runManifestNames),
            locations: ProblemLocationResolver()
        )
    }
}

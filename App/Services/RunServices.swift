import CoreKit
import Foundation

/// What the Run segment needs from the outside (step 47), built once by the composition root (`AppEnvironment+Run`).
struct RunServices: Sendable {
    /// Reads the project's manifests into tasks (FileSystemKit's `ProjectTaskDetector`).
    let detector: any ProjectTaskDetecting
    /// Turns a run's output into problems (ProcessKit's `BuildOutputProblemParser`).
    let parser: any BuildProblemParsing
    /// Tells whether a file event changed a manifest.
    let manifests: RunManifestProbe
    /// Resolves the problems' paths against the disk.
    let locations: ProblemLocationResolver
}

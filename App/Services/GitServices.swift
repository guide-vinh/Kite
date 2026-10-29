import CoreKit

/// The git services of one workspace, built by the composition root once the shell environment is ready.
struct GitServices: Sendable {
    let status: any GitService
    let ignore: any IgnoreChecking
}

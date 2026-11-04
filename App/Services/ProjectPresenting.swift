/// Opens (or focuses) a project's window. `ProjectWindowPresenter` in the app (built from the calling view's window
/// actions); a recorder in tests.
@MainActor
protocol ProjectPresenting {
    func present(_ project: Project)
}

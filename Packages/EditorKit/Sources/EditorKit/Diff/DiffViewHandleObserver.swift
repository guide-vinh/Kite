/// The view side of a `DiffViewHandle`.
@MainActor
protocol DiffViewHandleObserver: AnyObject {
    func handleDidChangeDocument()
    func handleDidRequest()
    func handleFindMatchCount() -> Int
    func handle(goToHunk direction: DiffHunkNavigator.Direction)
    func handleDidChangeAccessories()
    func handleCurrentHunk() -> Int?
}

/// The DRAGTABS checks (`DT.*`): a terminal tab dragged between the panel and the editor strip keeps its session.
@MainActor
enum DragTabsGroup {
    static func checks() -> [any Check] {
        [DragTabMoveCheck(), DragPointerCheck()]
    }
}

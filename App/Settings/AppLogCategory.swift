import CoreKit

extension LogCategory {
    /// Log category of the app target (composition root, view models, app services).
    static let app = LogCategory(name: "App")
    /// Debug-only trace of tab drags (`TabDragTrace`).
    static let dragTabs = LogCategory(name: "dragtabs")
}

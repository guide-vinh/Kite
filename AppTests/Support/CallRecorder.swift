/// Records the values a main-actor callback receives (a box, so escaping `@MainActor` closures can append).
@MainActor
final class CallRecorder<Value> {
    private(set) var values: [Value] = []

    func record(_ value: Value) {
        values.append(value)
    }

    var count: Int {
        values.count
    }
}

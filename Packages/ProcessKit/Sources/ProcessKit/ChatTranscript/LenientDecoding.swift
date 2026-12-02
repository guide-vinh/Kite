extension KeyedDecodingContainer {
    /// The value for `key`, or nil when it is absent or of another type: the transcript format is undocumented and
    /// changes (design §11), so one odd field must not lose the whole line.
    func lenient<Value: Decodable>(_: Value.Type, forKey key: Key) -> Value? {
        // `try?`: a missing or mistyped optional field is expected and means "not there".
        (try? decodeIfPresent(Value.self, forKey: key)) ?? nil
    }
}

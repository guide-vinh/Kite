/// A value read from a file, with the file's stamp at the time: valid while the stamp is unchanged (step 52).
struct AgentStampedValue<Value: Sendable>: Sendable {
    let stamp: AgentFileStamp
    let value: Value
}

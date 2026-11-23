extension PseudoTerminal {
    /// Whether the child's terminal is at a secret prompt (`PTYSecretPrompt`); `false` once the session ended. Read
    /// under the lock that guards closing the master, so a closed or reused descriptor is never read.
    var isAtSecretPrompt: Bool {
        guard isRunning else {
            return false
        }
        do {
            return try master.withOpenDescriptor { descriptor in PTYSecretPrompt.read(descriptor: descriptor) } ?? false
        } catch {
            return false // Unreachable: the body never throws, and `withOpenDescriptor` only throws the body's error.
        }
    }
}

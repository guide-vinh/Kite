/// What a terminal tab's rename field (FR-TERM-17) does as it gains and loses the keyboard, and as Return or Escape
/// end it. A focus loss commits only after the field really had the keyboard: a field that appears from the context
/// menu on a loaded machine can be told it lost the keyboard before it ever got it (run 48535178717 t05: the field
/// closed 600 ms after Rename Tab… with nothing typed), and that must not close it. The field ends once: whatever
/// comes after the first commit or cancel (the focus loss of a field being removed) does nothing.
struct TerminalTabRenameFocus: Equatable, Sendable {
    /// How the field ends.
    enum Ending: Equatable, Sendable {
        case commit
        case cancel
    }

    /// The field has had the keyboard at least once.
    private(set) var hadFocus = false
    /// The field has committed or cancelled.
    private(set) var isFinished = false

    /// The field took the keyboard.
    mutating func gainFocus() {
        hadFocus = true
    }

    /// The field lost the keyboard: a commit, once it had it (a click elsewhere); nothing before that.
    mutating func loseFocus() -> Ending? {
        guard hadFocus else {
            return nil
        }
        return finish(.commit)
    }

    /// Return: a commit.
    mutating func submit() -> Ending? {
        finish(.commit)
    }

    /// Escape: a cancel.
    mutating func cancel() -> Ending? {
        finish(.cancel)
    }

    private mutating func finish(_ ending: Ending) -> Ending? {
        guard !isFinished else {
            return nil
        }
        isFinished = true
        return ending
    }
}

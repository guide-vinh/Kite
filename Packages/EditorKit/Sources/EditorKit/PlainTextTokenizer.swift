/// Plain text: no tokens, nothing ever open.
struct PlainTextTokenizer: SyntaxTokenizer {
    func tokenize(line _: String, startState _: LineState) -> SyntaxLineResult {
        SyntaxLineResult(tokens: [], endState: .normal)
    }
}

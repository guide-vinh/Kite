/// TypeScript (also TSX): JavaScript plus the type-level keywords.
enum TypeScriptSyntaxRules {
    static let rules = JavaScriptSyntaxRules.make(
        keywords: JavaScriptSyntaxRules.keywords + [
            "abstract", "any", "asserts", "bigint", "boolean", "declare", "enum", "implements", "infer",
            "interface", "is", "keyof", "module", "namespace", "never", "number", "object", "override", "private",
            "protected", "public", "readonly", "satisfies", "string", "symbol", "type", "unique", "unknown",
        ]
    )
}
